/*
    SPDX-FileCopyrightText: 2021-2025 Matin Lotfaliei <matinlotfali@gmail.com>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-3.0-or-later

    Adapted from KDE-Rounded-Corners (https://github.com/matinlotfali/KDE-Rounded-Corners):
    recalibrated to Windows 11 26H2 Build 26300.9974 corner radii, 1 DIP surface/accent
    border strokes, Direct2D linear-light Mica / AcrylicLuminosity / Smoke shaders, KWin 6.8
    colormanagement.glsl, and zero-seam SSD/CSD/frameless shadows.
*/
#include "cornersshader.h"

#include <core/colorspace.h>
#include <core/region.h>
#include <opengl/glshader.h>
#include <opengl/glshadermanager.h>
#include <opengl/gltexture.h>
#include <opengl/glvertexbuffer.h>

#include <epoxy/gl.h>
#include <algorithm>
#include <array>
#include <cmath>

namespace WindowsModern
{

namespace
{

inline float srgbChannelToLinear(float c)
{
    c = std::clamp(c, 0.0f, 1.0f);
    return (c <= 0.04045f) ? (c / 12.92f) : std::pow((c + 0.055f) / 1.055f, 2.4f);
}

constexpr const char kWindowFragmentShader[] = R"GLSL(#version 140
#include "sdf.glsl"
#include "saturation.glsl"
#include "colormanagement.glsl"

uniform sampler2D sampler;
uniform vec4 modulation;

uniform vec2 u_frameSize;       // (frameW, frameH) in scaled pixels; position0 == (0,0) at frame top-left
uniform vec4 u_radius;
uniform vec4 u_borderColor;     // straight sRGB + alpha
uniform float u_borderThickness;
uniform vec3 u_shadowParams;
uniform float u_smokeAlpha;

in vec2 texcoord0;
in vec2 position0;

out vec4 fragColor;

bool inRoundedQuadrant(vec2 rel, vec2 halfExtents, vec4 radius)
{
    bool topLeft = (radius.x > 0.5)
        && (rel.x < -halfExtents.x + radius.x)
        && (rel.y < -halfExtents.y + radius.x);
    bool topRight = (radius.y > 0.5)
        && (rel.x > halfExtents.x - radius.y)
        && (rel.y < -halfExtents.y + radius.y);
    bool bottomLeft = (radius.z > 0.5)
        && (rel.x < -halfExtents.x + radius.z)
        && (rel.y > halfExtents.y - radius.z);
    bool bottomRight = (radius.w > 0.5)
        && (rel.x > halfExtents.x - radius.w)
        && (rel.y > halfExtents.y - radius.w);
    return topLeft || topRight || bottomLeft || bottomRight;
}

// Exact two-segment piecewise-linear falloff matching window-frames.py's Aurorae
// <linearGradient> (t=0 -> 1.0, t=0.45 -> 0.30, t=1.0 -> 0.0).
float auroraeShadowFalloff(float t)
{
    if (t <= 0.45) {
        return mix(1.0, 0.30, t / 0.45);
    }
    return mix(0.30, 0.0, (t - 0.45) / 0.55);
}

void main(void)
{
    vec2 center = 0.5 * u_frameSize;
    vec2 halfExtents = center;
    vec2 rel = position0 - center;

    float d = sdfRoundedBox(position0, center, halfExtents, u_radius);
    float aa = max(fwidth(d), 0.75);
    float shapeMask = 1.0 - clamp(0.5 + d / aa, 0.0, 1.0);
    vec2 uvPerPx = vec2(dFdx(texcoord0.x), dFdy(texcoord0.y));

    vec4 rawTex = texture(sampler, texcoord0);
    vec4 texNits = encodingToNits(rawTex,
                                  sourceNamedTransferFunction,
                                  sourceTransferFunctionParams.x,
                                  sourceTransferFunctionParams.y);
    float refNits = max(sourceReferenceLuminance, 1.0);

    // Windows 11 26H2 SmokeFillColorDefault (#4D000000) dim on modal parent windows.
    if (u_smokeAlpha > 0.001 && shapeMask > 0.001) {
        texNits.rgb *= (1.0 - u_smokeAlpha);
    }

    // Partition-of-unity composition: effectiveInner + effectiveBorder + (1 - shapeMask) == shapeMask + (1 - shapeMask).
    // On all frameless/CSD windows (u_shadowParams.z < 0.5 || u_shadowParams.z >= 1.5), gate the
    // 1 DIP border strictly to solid/translucent window surfaces (alpha >= 0.50..0.85) so clients
    // with larger native corner radii (e.g. GTK4/Libadwaita 12 DIP) or transparent CSD drop-shadow
    // margins (e.g. Electron `frame: false, transparent: true` apps) never receive a floating
    // border ring over transparent pixels or faint CSS shadow tails.
    float innerMask = shapeMask;
    float borderBand = 0.0;
    if (u_borderThickness > 0.0 && u_borderColor.a > 0.0 && shapeMask > 0.0001) {
        innerMask = 1.0 - clamp(0.5 + (d + u_borderThickness) / aa, 0.0, 1.0);
        borderBand = clamp(shapeMask - innerMask, 0.0, 1.0);
    }
    vec4 result;
    if (borderBand > 0.0001) {
        bool isServerDecorated = (u_shadowParams.z > 0.5 && u_shadowParams.z < 1.5);
        float csdCoverage = isServerDecorated ? 1.0 : smoothstep(0.50, 0.85, texNits.a);
        float effectiveBorder = borderBand * csdCoverage;
        float effectiveInner = shapeMask - effectiveBorder;
        // u_borderColor.rgb is pre-linearized on CPU in applyWindowUniforms().
        vec4 borderNits = vec4(u_borderColor.rgb * refNits * u_borderColor.a, u_borderColor.a);
        result = texNits * effectiveInner + borderNits * effectiveBorder;
    } else {
        result = texNits * shapeMask;
    }

    if (shapeMask < 0.999) {
        vec4 shadowNits = vec4(0.0);
        bool outsideFrame = position0.x < 0.0 || position0.y < 0.0
            || position0.x > u_frameSize.x
            || position0.y > u_frameSize.y;
        if (u_shadowParams.z > 0.5 && u_shadowParams.z < 1.5) {
            if (inRoundedQuadrant(rel, halfExtents, u_radius)) {
                float t = clamp(max(d, 0.0) / max(u_shadowParams.x, 1.0), 0.0, 1.0);
                float sAlpha = u_shadowParams.y * auroraeShadowFalloff(t);
                shadowNits = vec4(0.0, 0.0, 0.0, sAlpha);
            } else if (outsideFrame) {
                shadowNits = texNits;
            }
        } else if (u_shadowParams.z >= 1.5) {
            if (outsideFrame || texNits.a < 0.75) {
                shadowNits = texNits;
            } else {
                // Probe the CSD/KWindowShadow exterior 1.5 px outside the adjacent straight
                // edge so a clipped square CSD corner continues the window's actual exterior
                // shadow inward to the 8 DIP arc with zero step discontinuity at position0 == 0.
                float probeDx = (rel.x < 0.0) ? (-position0.x - 1.5) : (u_frameSize.x - position0.x + 1.5);
                float probeDy = (rel.y < 0.0) ? max(0.0, 16.0 - position0.y) : min(0.0, (u_frameSize.y - 16.0) - position0.y);
                vec2 probeUv = texcoord0 + vec2(probeDx * uvPerPx.x, probeDy * uvPerPx.y);
                vec4 probeNits = encodingToNits(texture(sampler, probeUv),
                                                sourceNamedTransferFunction,
                                                sourceTransferFunctionParams.x,
                                                sourceTransferFunctionParams.y);
                float t = clamp(max(d - 1.5, 0.0) / max(u_shadowParams.x, 1.0), 0.0, 1.0);
                shadowNits = probeNits * auroraeShadowFalloff(t);
            }
        }
        result += shadowNits * (1.0 - shapeMask);
    }

    result.rgb = (colorimetryTransform * vec4(result.rgb, 1.0)).rgb;
    result = adjustSaturation(result);
    result *= modulation;
    result.rgb = doTonemapping(result.rgb);
    result = nitsToDestinationEncoding(result);
    fragColor = result;
}
)GLSL";

constexpr const char kFramelessShadowFragmentShader[] = R"GLSL(#version 140
#include "sdf.glsl"
#include "colormanagement.glsl"

uniform vec4 modulation;
uniform vec4 u_shadowFrameBox;
uniform vec4 u_shadowRadius;
uniform vec3 u_shadowParams;

in vec2 position0;
out vec4 fragColor;

float auroraeShadowFalloff(float t)
{
    if (t <= 0.45) {
        return mix(1.0, 0.30, t / 0.45);
    }
    return mix(0.30, 0.0, (t - 0.45) / 0.55);
}

void main(void)
{
    vec2 center = u_shadowFrameBox.xy;
    vec2 halfExtents = u_shadowFrameBox.zw;

    // Cut out the window's own rounded interior so zero overdraw occurs inside opaque clients.
    float dWin = sdfRoundedBox(position0, center, halfExtents, u_shadowRadius);
    float aa = max(fwidth(dWin), 0.75);
    float outsideMask = clamp(0.5 + dWin / aa, 0.0, 1.0);
    if (outsideMask <= 0.001) {
        discard;
    }

    // Subtle downward key-light offset matching Windows 11 26H2 ThemeShadow elevation.
    vec2 shadowCenter = center + vec2(0.0, u_shadowParams.z);
    float dShadow = sdfRoundedBox(position0, shadowCenter, halfExtents, u_shadowRadius);
    float t = clamp(max(dShadow, 0.0) / max(u_shadowParams.x, 1.0), 0.0, 1.0);
    float alpha = u_shadowParams.y * auroraeShadowFalloff(t) * outsideMask;

    vec4 result = vec4(0.0, 0.0, 0.0, alpha) * modulation;
    result = encodingToNits(result, sourceNamedTransferFunction, sourceTransferFunctionParams.x, sourceTransferFunctionParams.y);
    result.rgb = (colorimetryTransform * vec4(result.rgb, 1.0)).rgb;
    result.rgb = doTonemapping(result.rgb);
    result = nitsToDestinationEncoding(result);
    fragColor = result;
}
)GLSL";

constexpr const char kAcrylicLuminosityFragmentShader[] = R"GLSL(#version 140
#include "sdf.glsl"
#include "colormanagement.glsl"

uniform sampler2D sampler;
uniform vec4 modulation;
uniform vec4 u_acrylicBox;
uniform vec4 u_acrylicRadius;
uniform vec4 u_acrylicUvClamp; // (uMin, vMin, uMax, vMax) inside freshly blitted FBO region
uniform vec4 u_acrylicTint;    // (tint.rgb in straight sRGB, linear tintOpacity)
uniform vec3 u_acrylicParams;  // (luminosityOpacity, noiseStrength, backdropIsSrgb)
uniform vec4 u_acrylicBaseVeil;// (veil.rgb in straight sRGB, veilAlpha) for exact SrcOver compensation

in vec2 texcoord0;
in vec2 position0;
out vec4 fragColor;

float d2dLuminance(vec3 c)
{
    return dot(c, vec3(0.30, 0.59, 0.11));
}

vec3 clipColor(vec3 c)
{
    float l = d2dLuminance(c);
    float n = min(min(c.r, c.g), c.b);
    float x = max(max(c.r, c.g), c.b);
    if (n < 0.0 && (l - n) > 1e-5) {
        c = l + ((c - l) * l) / (l - n);
    }
    if (x > 1.0 && (x - l) > 1e-5) {
        c = l + ((c - l) * (1.0 - l)) / (x - l);
    }
    return clamp(c, 0.0, 1.0);
}

// Tile-free monochrome grain calibrated to WinUI NoiseAsset_256X256_PNG.
float acrylicGrain(vec2 fragPos)
{
    vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
    return fract(magic.z * fract(dot(floor(fragPos), magic.xy))) - 0.5;
}

void main(void)
{
    float d = sdfRoundedBox(position0, u_acrylicBox.xy, u_acrylicBox.zw, u_acrylicRadius);
    float aa = max(fwidth(d), 0.75);
    float mask = 1.0 - clamp(0.5 + d / aa, 0.0, 1.0);
    if (mask <= 0.001) {
        discard;
    }

    vec2 safeUv = clamp(texcoord0, u_acrylicUvClamp.xy, u_acrylicUvClamp.zw);
    vec4 rawTex = texture(sampler, safeUv);

    vec4 nits = encodingToNits(vec4(rawTex.rgb, 1.0),
                               sourceNamedTransferFunction,
                               sourceTransferFunctionParams.x,
                               sourceTransferFunctionParams.y);
    float refNits = max(sourceReferenceLuminance, 1.0);
    vec3 backdropLin = clamp(nits.rgb / refNits, 0.0, 1.0);
    vec3 backdropSrgb = linearToSrgb(backdropLin);

    // Direct2D AcrylicBrush effect graph (21h1_themeresources.xbf / TaskbarResources.xbf):
    // 1. D2D1_BLEND_MODE_LUMINOSITY in perceptual sRGB;
    // 2. D2D1_COMPOSITE_MODE_SOURCE_OVER TintColor blend in perceptual sRGB;
    // 3. SourceOver of NoiseAsset_256X256_PNG with opacity 0.02.
    // Use procedural monochrome samples as the existing texture approximation.
    vec3 tintSrgb = clamp(u_acrylicTint.rgb, 0.0, 1.0);
    float bLum = d2dLuminance(backdropSrgb);
    float tLum = d2dLuminance(tintSrgb);
    float targetLum = mix(bLum, tLum, u_acrylicParams.x);
    vec3 lumSrgb = clipColor(backdropSrgb + (targetLum - bLum));

    vec3 compSrgb = mix(lumSrgb, tintSrgb, clamp(u_acrylicTint.a, 0.0, 1.0));
    float grain = acrylicGrain(gl_FragCoord.xy) + 0.5;
    vec3 outSrgb = mix(compSrgb, vec3(grain), clamp(u_acrylicParams.y, 0.0, 1.0));

    vec3 targetLin = srgbToLinear(outSrgb);
    vec4 targetNits = vec4(targetLin * refNits, 1.0);
    targetNits.rgb = (colorimetryTransform * vec4(targetNits.rgb, 1.0)).rgb;
    targetNits.rgb = doTonemapping(targetNits.rgb);
    vec3 dstTarget = nitsToDestinationEncoding(targetNits).rgb;

    // Invert the client surface's base veil in the renderTarget's actual destination
    // transfer-function encoding (gamma22 on default SDR outputs, linear nits on
    // PreferAccuracy / FP16, or PQ on HDR) so KWin's subsequent GL_ONE /
    // GL_ONE_MINUS_SRC_ALPHA blend reconstructs dstTarget identically in every mode.
    if (u_acrylicBaseVeil.a > 0.001 && u_acrylicBaseVeil.a < 0.95) {
        vec4 veilNits = vec4(srgbToLinear(u_acrylicBaseVeil.rgb) * refNits, 1.0);
        veilNits.rgb = (colorimetryTransform * vec4(veilNits.rgb, 1.0)).rgb;
        veilNits.rgb = doTonemapping(veilNits.rgb);
        vec3 dstVeil = nitsToDestinationEncoding(veilNits).rgb;
        vec4 whiteNits = vec4(vec3(refNits), 1.0);
        whiteNits.rgb = (colorimetryTransform * vec4(whiteNits.rgb, 1.0)).rgb;
        whiteNits.rgb = doTonemapping(whiteNits.rgb);
        vec3 dstWhite = max(nitsToDestinationEncoding(whiteNits).rgb, dstTarget);
        dstTarget = clamp((dstTarget - u_acrylicBaseVeil.a * dstVeil) / (1.0 - u_acrylicBaseVeil.a),
                          vec3(0.0), dstWhite);
    }

    fragColor = vec4(dstTarget * mask * modulation.rgb, mask * modulation.a);
}
)GLSL";

} // namespace

CornersShaderManager::CornersShaderManager()
{
    auto *mgr = KWin::ShaderManager::instance();
    if (!mgr) {
        return;
    }

    m_windowShader = mgr->generateCustomShader(
        KWin::ShaderTrait::MapTexture | KWin::ShaderTrait::RoundedCorners
            | KWin::ShaderTrait::Modulate | KWin::ShaderTrait::AdjustSaturation
            | KWin::ShaderTrait::TransformColorspace,
        QByteArray(),
        QByteArray::fromRawData(kWindowFragmentShader, sizeof(kWindowFragmentShader) - 1));

    if (m_windowShader) {
        m_locFrameSize = m_windowShader->uniformLocation("u_frameSize");
        m_locRadius = m_windowShader->uniformLocation("u_radius");
        m_locBorderColor = m_windowShader->uniformLocation("u_borderColor");
        m_locBorderThickness = m_windowShader->uniformLocation("u_borderThickness");
        m_locShadowParams = m_windowShader->uniformLocation("u_shadowParams");
        m_locSmokeAlpha = m_windowShader->uniformLocation("u_smokeAlpha");
    }

    m_shadowShader = mgr->generateCustomShader(
        KWin::ShaderTrait::RoundedCorners | KWin::ShaderTrait::Modulate
            | KWin::ShaderTrait::TransformColorspace,
        QByteArray(),
        QByteArray::fromRawData(kFramelessShadowFragmentShader, sizeof(kFramelessShadowFragmentShader) - 1));

    if (m_shadowShader) {
        m_shadowLocFrameBox = m_shadowShader->uniformLocation("u_shadowFrameBox");
        m_shadowLocRadius = m_shadowShader->uniformLocation("u_shadowRadius");
        m_shadowLocParams = m_shadowShader->uniformLocation("u_shadowParams");
    }

    m_acrylicShader = mgr->generateCustomShader(
        KWin::ShaderTrait::MapTexture | KWin::ShaderTrait::RoundedCorners
            | KWin::ShaderTrait::Modulate | KWin::ShaderTrait::TransformColorspace,
        QByteArray(),
        QByteArray::fromRawData(kAcrylicLuminosityFragmentShader, sizeof(kAcrylicLuminosityFragmentShader) - 1));

    if (m_acrylicShader) {
        m_acrylicLocBox = m_acrylicShader->uniformLocation("u_acrylicBox");
        m_acrylicLocRadius = m_acrylicShader->uniformLocation("u_acrylicRadius");
        m_acrylicLocUvClamp = m_acrylicShader->uniformLocation("u_acrylicUvClamp");
        m_acrylicLocTint = m_acrylicShader->uniformLocation("u_acrylicTint");
        m_acrylicLocParams = m_acrylicShader->uniformLocation("u_acrylicParams");
        m_acrylicLocBaseVeil = m_acrylicShader->uniformLocation("u_acrylicBaseVeil");
    }
}

CornersShaderManager::~CornersShaderManager() = default;

bool CornersShaderManager::isValid() const
{
    return m_windowShader != nullptr
        && m_shadowShader != nullptr
        && m_acrylicShader != nullptr;
}

KWin::GLShader *CornersShaderManager::windowShader() const
{
    return m_windowShader.get();
}

void CornersShaderManager::applyWindowUniforms(const WindowCornerUniforms &u) const
{
    if (!m_windowShader) {
        return;
    }
    auto *mgr = KWin::ShaderManager::instance();
    mgr->pushShader(m_windowShader.get());
    m_windowShader->setUniform(m_locFrameSize, u.frameSizePx);
    m_windowShader->setUniform(m_locRadius, u.cornerRadiusPx);
    m_windowShader->setUniform(m_locBorderColor,
                               QVector4D(srgbChannelToLinear(float(u.borderColor.redF())),
                                         srgbChannelToLinear(float(u.borderColor.greenF())),
                                         srgbChannelToLinear(float(u.borderColor.blueF())),
                                         float(u.borderColor.alphaF())));
    m_windowShader->setUniform(m_locBorderThickness, u.borderThicknessPx);
    m_windowShader->setUniform(m_locShadowParams,
                               QVector3D(u.shadowSpreadPx, u.shadowPeakAlpha, u.shadowMode));
    m_windowShader->setUniform(m_locSmokeAlpha, u.smokeAlpha);
    mgr->popShader();
}

void CornersShaderManager::drawFramelessShadow(
    const QRectF &quadLocalScaled,
    const FramelessShadowUniforms &u,
    const std::shared_ptr<KWin::ColorDescription> &targetColorspace,
    const KWin::Region &scissorRegion,
    bool hardwareClip) const
{
    if (!m_shadowShader || quadLocalScaled.isEmpty() || u.shadowParams.y() <= 0.001f || u.windowOpacity <= 0.01f) {
        return;
    }
    if (hardwareClip && scissorRegion.isEmpty()) {
        return;
    }
    auto *vbo = KWin::GLVertexBuffer::streamingBuffer();
    auto *mgr = KWin::ShaderManager::instance();
    if (!vbo || !mgr) {
        return;
    }

    const float x0 = float(quadLocalScaled.left());
    const float y0 = float(quadLocalScaled.top());
    const float x1 = float(quadLocalScaled.right());
    const float y1 = float(quadLocalScaled.bottom());

    const std::array<QVector2D, 6> verts = {
        QVector2D(x0, y0),
        QVector2D(x1, y0),
        QVector2D(x0, y1),
        QVector2D(x1, y0),
        QVector2D(x1, y1),
        QVector2D(x0, y1),
    };

    const GLboolean scissorWasEnabled = glIsEnabled(GL_SCISSOR_TEST);
    if (hardwareClip && !scissorWasEnabled) {
        glEnable(GL_SCISSOR_TEST);
    }

    const GLboolean blendWasEnabled = glIsEnabled(GL_BLEND);
    if (!blendWasEnabled) {
        glEnable(GL_BLEND);
    }
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

    mgr->pushShader(m_shadowShader.get());
    m_shadowShader->setUniform(KWin::GLShader::Mat4Uniform::ModelViewProjectionMatrix, u.mvp);
    m_shadowShader->setUniform(KWin::GLShader::Vec4Uniform::ModulationConstant,
                               QVector4D(u.windowOpacity, u.windowOpacity, u.windowOpacity, u.windowOpacity));
    m_shadowShader->setColorspaceUniforms(
        KWin::ColorDescription::sRGB,
        targetColorspace ? targetColorspace : KWin::ColorDescription::sRGB,
        KWin::RenderingIntent::Perceptual);
    m_shadowShader->setUniform(m_shadowLocFrameBox, u.frameCenterAndHalfExtentsPx);
    m_shadowShader->setUniform(m_shadowLocRadius, u.cornerRadiusPx);
    m_shadowShader->setUniform(m_shadowLocParams, u.shadowParams);

    vbo->reset();
    vbo->setVertices(verts);
    if (hardwareClip) {
        vbo->render(scissorRegion, GL_TRIANGLES, true);
    } else {
        vbo->render(GL_TRIANGLES);
    }
    vbo->unbindArrays();

    mgr->popShader();

    if (!blendWasEnabled) {
        glDisable(GL_BLEND);
    }
    if (hardwareClip && !scissorWasEnabled) {
        glDisable(GL_SCISSOR_TEST);
    }
}

void CornersShaderManager::drawAcrylicRect(
    const QRectF &quadRenderSpace,
    const QVector4D &uvTopLeftBottomRight,
    const AcrylicPassUniforms &u,
    const std::shared_ptr<KWin::ColorDescription> &targetColorspace,
    const KWin::Region &scissorRegion,
    bool hardwareClip) const
{
    if (!m_acrylicShader || !u.backdropTexture || u.backdropTexture->isNull()
        || quadRenderSpace.isEmpty() || u.opacity <= 0.01f) {
        return;
    }
    if (hardwareClip && scissorRegion.isEmpty()) {
        return;
    }
    auto *vbo = KWin::GLVertexBuffer::streamingBuffer();
    auto *mgr = KWin::ShaderManager::instance();
    if (!vbo || !mgr) {
        return;
    }

    const float x0 = float(quadRenderSpace.left());
    const float y0 = float(quadRenderSpace.top());
    const float x1 = float(quadRenderSpace.right());
    const float y1 = float(quadRenderSpace.bottom());

    const float u0 = uvTopLeftBottomRight.x();
    const float vTop = uvTopLeftBottomRight.y();
    const float u1 = uvTopLeftBottomRight.z();
    const float vBot = uvTopLeftBottomRight.w();

    const std::array<KWin::GLVertex2D, 6> verts = {
        KWin::GLVertex2D{QVector2D(x0, y0), QVector2D(u0, vTop)},
        KWin::GLVertex2D{QVector2D(x1, y0), QVector2D(u1, vTop)},
        KWin::GLVertex2D{QVector2D(x0, y1), QVector2D(u0, vBot)},
        KWin::GLVertex2D{QVector2D(x1, y0), QVector2D(u1, vTop)},
        KWin::GLVertex2D{QVector2D(x1, y1), QVector2D(u1, vBot)},
        KWin::GLVertex2D{QVector2D(x0, y1), QVector2D(u0, vBot)},
    };

    const GLboolean scissorWasEnabled = glIsEnabled(GL_SCISSOR_TEST);
    if (hardwareClip && !scissorWasEnabled) {
        glEnable(GL_SCISSOR_TEST);
    }

    const GLboolean blendWasEnabled = glIsEnabled(GL_BLEND);
    if (!blendWasEnabled) {
        glEnable(GL_BLEND);
    }
    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

    glActiveTexture(GL_TEXTURE0);
    u.backdropTexture->bind();

    mgr->pushShader(m_acrylicShader.get());
    m_acrylicShader->setUniform(KWin::GLShader::Mat4Uniform::ModelViewProjectionMatrix, u.mvp);
    m_acrylicShader->setUniform(KWin::GLShader::IntUniform::Sampler, 0);
    m_acrylicShader->setUniform(KWin::GLShader::Vec4Uniform::ModulationConstant,
                                QVector4D(u.opacity, u.opacity, u.opacity, u.opacity));
    const auto dstColor = targetColorspace ? targetColorspace : KWin::ColorDescription::sRGB;
    const auto srcColor = u.backdropIsSrgb ? KWin::ColorDescription::sRGB : dstColor;
    m_acrylicShader->setColorspaceUniforms(
        srcColor,
        dstColor,
        KWin::RenderingIntent::Perceptual);
    m_acrylicShader->setUniform(m_acrylicLocBox, u.boxCenterAndHalfExtentsPx);
    m_acrylicShader->setUniform(m_acrylicLocRadius, u.cornerRadiusPx);
    m_acrylicShader->setUniform(m_acrylicLocUvClamp, u.uvClampBounds);
    m_acrylicShader->setUniform(m_acrylicLocTint,
                                QVector4D(float(u.tintColor.redF()),
                                          float(u.tintColor.greenF()),
                                          float(u.tintColor.blueF()),
                                          u.tintOpacity));
    m_acrylicShader->setUniform(m_acrylicLocParams,
                                QVector3D(u.luminosityOpacity,
                                          u.noiseStrength,
                                          u.backdropIsSrgb ? 1.0f : 0.0f));
    m_acrylicShader->setUniform(m_acrylicLocBaseVeil,
                                QVector4D(float(u.baseVeilColor.redF()),
                                          float(u.baseVeilColor.greenF()),
                                          float(u.baseVeilColor.blueF()),
                                          u.baseVeilOpacity));

    vbo->reset();
    vbo->setVertices(verts);
    if (hardwareClip) {
        vbo->render(scissorRegion, GL_TRIANGLES, true);
    } else {
        vbo->render(GL_TRIANGLES);
    }
    vbo->unbindArrays();

    mgr->popShader();
    u.backdropTexture->unbind();

    if (!blendWasEnabled) {
        glDisable(GL_BLEND);
    }
    if (hardwareClip && !scissorWasEnabled) {
        glDisable(GL_SCISSOR_TEST);
    }
}

} // namespace WindowsModern

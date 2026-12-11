/*
    SPDX-FileCopyrightText: 2021-2025 Matin Lotfaliei <matinlotfali@gmail.com>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-3.0-or-later

    Adapted from KDE-Rounded-Corners (https://github.com/matinlotfali/KDE-Rounded-Corners)
    for Windows 11 26H2 Build 26300.9974 compositor window rounded corners, 1px surface/accent
    border strokes, DirectComposition Mica / AcrylicLuminosity / Smoke materials, and zero-seam
    elevation shadows on KWin 6.8+.
*/
#include <epoxy/gl.h>

#include "cornerseffect.h"

#include <core/output.h>
#include <core/pixelgrid.h>
#include <core/rendertarget.h>
#include <core/renderviewport.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <effect/quickeffect.h>
#include <opengl/glframebuffer.h>
#include <opengl/gltexture.h>
#include <scene/surfaceitem.h>
#include <wayland/slide.h>
#include <wayland/surface.h>
#include <window.h>

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPainterPath>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSGSimpleTextureNode>
#include <QSGTexture>
#include <QStandardPaths>
#include <QUrl>
#include <QUuid>

#include <algorithm>
#include <cmath>
#include <cstdint>

using namespace Qt::StringLiterals;

namespace WindowsModern
{

// The last complete live blur sample belongs to the EffectWindow, not the
// Wayland surface (which is destroyed before the close animation finishes).
// Keeping it in local card coordinates avoids sampling previously composited
// Acrylic pixels or switching blur kernels during retraction.
struct AcrylicBackdropSnapshot {
    std::unique_ptr<KWin::GLTexture> texture;
    std::unique_ptr<KWin::GLFramebuffer> fbo;
    KWin::RectF frame;
    KWin::RectF viewport;
    KWin::Rect bounds;
    std::vector<KWin::RectF> cards;
    std::shared_ptr<KWin::ColorDescription> colorspace;
    double scale = 0.0;
};

namespace
{

// Windows 11 26H2 Build 26300.9974 CommonStyles.xbf, 21h1_themeresources.xbf & DWM constants:
// OverlayCornerRadius = 8 DIP (normal/dialog/CSD/frameless/menus/flyouts), ControlCornerRadius = 4 DIP (utility).
constexpr float kNormalCornerRadiusDip = 8.0f;
constexpr float kUtilityCornerRadiusDip = 4.0f;
constexpr float kKvantumTooltipRadiusDip = 4.0f;
constexpr float kPlasmaTooltipRadiusDip = 4.0f;
constexpr float kBorderThicknessDip = 1.0f;
constexpr float kShadowSpreadDip = 12.0f;
constexpr float kFramelessShadowOffsetYDip = 2.0f;
// Keep the compositor corner/frameless shadow aligned with the Aurorae generator.
// These peaks are visual calibration values, not extracted DWM constants.
constexpr float kActiveShadowPeakAlpha = 0.22f;
constexpr float kInactiveShadowPeakAlpha = 0.12f;
// Wider elevation shadow for menus; keep the normal-window and tooltip metrics.
constexpr float kMenuShadowSpreadDip = 16.0f;
constexpr float kMenuShadowOffsetYDip = 3.0f;
constexpr float kPopupShadowPeakAlpha = 0.22f;
constexpr float kTooltipShadowPeakAlpha = 0.16f; // Match the lower elevation tooltip profile.
constexpr float kSmokeDimPeakAlpha = float(0x4D) / 255.0f; // 26H2 SmokeFillColorDefault #4D000000
constexpr double kTransitionDurationMs = 120.0;
constexpr double kSnapEdgeToleranceDip = 2.0;
constexpr int kTaskbarTextureWidth = 320;
constexpr int kTaskbarBlurRadius = 20;

bool isPlasmaSvgTooltip(const KWin::EffectWindow *w)
{
    return w && w->isTooltip() && w->window() && w->window()->shadow() != nullptr;
}

bool radiiAllZero(const QVector4D &r)
{
    return r.x() <= 0.05f && r.y() <= 0.05f && r.z() <= 0.05f && r.w() <= 0.05f;
}

bool radiiNearlyEqual(const QVector4D &a, const QVector4D &b)
{
    return std::abs(a.x() - b.x()) < 0.05f
        && std::abs(a.y() - b.y()) < 0.05f
        && std::abs(a.z() - b.z()) < 0.05f
        && std::abs(a.w() - b.w()) < 0.05f;
}

QColor lerpColor(const QColor &a, const QColor &b, float t)
{
    const float clamped = std::clamp(t, 0.0f, 1.0f);
    return QColor::fromRgbF(
        float(a.redF() + (b.redF() - a.redF()) * clamped),
        float(a.greenF() + (b.greenF() - a.greenF()) * clamped),
        float(a.blueF() + (b.blueF() - a.blueF()) * clamped),
        float(a.alphaF() + (b.alphaF() - a.alphaF()) * clamped));
}

QColor parseConfigColor(const QString &raw)
{
    const QString trimmed = raw.trimmed();
    if (trimmed.isEmpty()) {
        return {};
    }
    if (trimmed.startsWith(u'#')) {
        const QColor c(trimmed);
        return c.isValid() ? c : QColor();
    }
    const QStringList parts = trimmed.split(u',');
    if (parts.size() >= 3) {
        bool okR = false;
        bool okG = false;
        bool okB = false;
        const int r = parts[0].trimmed().toInt(&okR);
        const int g = parts[1].trimmed().toInt(&okG);
        const int b = parts[2].trimmed().toInt(&okB);
        int a = 255;
        if (parts.size() >= 4) {
            bool okA = false;
            const int parsedA = parts[3].trimmed().toInt(&okA);
            if (okA) {
                a = parsedA;
            }
        }
        if (okR && okG && okB) {
            return QColor(std::clamp(r, 0, 255),
                          std::clamp(g, 0, 255),
                          std::clamp(b, 0, 255),
                          std::clamp(a, 0, 255));
        }
    }
    return {};
}

bool transparencyMarkerDisabled()
{
    const QString dataHome = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    if (!dataHome.isEmpty() && QFileInfo::exists(dataHome + u"/windows-modern/transparency-off"_s)) {
        return true;
    }
    const QString home = QDir::homePath();
    return !home.isEmpty() && QFileInfo::exists(home + u"/.local/share/windows-modern/transparency-off"_s);
}

bool isSupportedImageFile(const QString &path)
{
    const QFileInfo info(path);
    if (!info.isFile()) {
        return false;
    }
    const QString ext = info.suffix().toLower();
    return ext == u"jpg"_s || ext == u"jpeg"_s || ext == u"png"_s
        || ext == u"webp"_s || ext == u"bmp"_s;
}

QString resolveWallpaperFromCandidate(const QString &raw, bool darkMode)
{
    QString cleaned = raw.trimmed();
    if (cleaned.isEmpty()) {
        return {};
    }
    if (cleaned.startsWith(u"file:"_s)) {
        const QUrl url(cleaned);
        if (!url.isLocalFile()) {
            return {};
        }
        cleaned = url.toLocalFile();
    }
    const QFileInfo info(cleaned);
    if (!info.exists()) {
        return {};
    }
    if (info.isFile()) {
        return isSupportedImageFile(cleaned) ? info.absoluteFilePath() : QString();
    }
    if (info.isDir()) {
        const QStringList subdirs = darkMode
            ? QStringList{u"contents/images_dark"_s, u"contents/images"_s}
            : QStringList{u"contents/images"_s};
        for (const QString &sub : subdirs) {
            const QDir dir(info.filePath() + u'/' + sub);
            if (!dir.exists()) {
                continue;
            }
            const QFileInfoList entries = dir.entryInfoList(
                QStringList{u"*.jpg"_s, u"*.jpeg"_s, u"*.png"_s, u"*.webp"_s, u"*.bmp"_s},
                QDir::Files,
                QDir::Name);
            if (!entries.isEmpty()) {
                return entries.constLast().absoluteFilePath();
            }
        }
    }
    return {};
}

struct DiscoveredWallpaper {
    QString path;
    int fillMode = 2; // Plasma org.kde.image: 0=Stretch, 1=PreserveAspectFit, 2=PreserveAspectCrop
};

DiscoveredWallpaper discoverDesktopWallpaper(bool darkMode)
{
    DiscoveredWallpaper result;
    auto applets = KSharedConfig::openConfig(
        QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"), KConfig::NoGlobals);
    const KConfigGroup containments(applets, QStringLiteral("Containments"));
    QString fallbackPath;
    int fallbackFillMode = 2;
    const QStringList ids = containments.groupList();
    for (const QString &id : ids) {
        const KConfigGroup c(&containments, id);
        const QString plugin = c.readEntry(QStringLiteral("plugin"), QString());
        if (plugin != u"org.kde.plasma.desktop"_s && plugin != u"org.kde.plasma.folder"_s) {
            continue;
        }
        if (c.readEntry(QStringLiteral("wallpaperplugin"), QString()) != u"org.kde.image"_s) {
            continue;
        }
        const KConfigGroup wpGen = c.group(QStringLiteral("Wallpaper"))
                                     .group(QStringLiteral("org.kde.image"))
                                     .group(QStringLiteral("General"));
        const int fillMode = wpGen.readEntry(QStringLiteral("FillMode"), 2);
        const QString resolved = resolveWallpaperFromCandidate(
            wpGen.readEntry(QStringLiteral("Image"), QString()), darkMode);
        if (resolved.isEmpty()) {
            continue;
        }
        if (c.readEntry(QStringLiteral("lastScreen"), -1) == 0) {
            result.path = resolved;
            result.fillMode = fillMode;
            return result;
        }
        if (fallbackPath.isEmpty()) {
            fallbackPath = resolved;
            fallbackFillMode = fillMode;
        }
    }

    auto globals = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
    for (const QString &groupName : {QStringLiteral("WindowsModernMaterial"), QStringLiteral("WindowsModernAccent")}) {
        const KConfigGroup grp(globals, groupName);
        const QString key = (groupName == u"WindowsModernMaterial"_s) ? QStringLiteral("Sample")
                                                                       : QStringLiteral("Palette");
        const QJsonObject obj = QJsonDocument::fromJson(grp.readEntry(key, QString()).toUtf8()).object();
        const QJsonArray walls = obj.value(u"wallpapers"_s).toArray();
        if (!walls.isEmpty()) {
            const QString candidate = walls.first().toObject().value(u"path"_s).toString();
            const QString resolved = resolveWallpaperFromCandidate(candidate, darkMode);
            if (!resolved.isEmpty()) {
                result.path = resolved;
                result.fillMode = fallbackPath.isEmpty() ? 2 : fallbackFillMode;
                return result;
            }
        }
    }

    if (!fallbackPath.isEmpty()) {
        result.path = fallbackPath;
        result.fillMode = fallbackFillMode;
        return result;
    }

    const QStringList pkgDirs = QStandardPaths::locateAll(
        QStandardPaths::GenericDataLocation,
        QStringLiteral("wallpapers/Windows-modern"),
        QStandardPaths::LocateDirectory);
    for (const QString &pkg : pkgDirs) {
        const QString resolved = resolveWallpaperFromCandidate(pkg, darkMode);
        if (!resolved.isEmpty()) {
            result.path = resolved;
            result.fillMode = 1;
            return result;
        }
    }
    return result;
}

QImage renderWallpaperForTarget(const QImage &src, const QSize &targetSize, int fillMode)
{
    if (src.isNull() || targetSize.isEmpty()) {
        return {};
    }
    if (fillMode == 0) {
        return src.scaled(targetSize, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
                  .convertToFormat(QImage::Format_RGBA8888);
    }
    QImage canvas(targetSize, QImage::Format_RGBA8888);
    canvas.fill(QColor(0, 0, 0, 255));
    const Qt::AspectRatioMode aspectMode = (fillMode == 1)
        ? Qt::KeepAspectRatio
        : Qt::KeepAspectRatioByExpanding;
    const QImage scaled = src.scaled(targetSize, aspectMode, Qt::SmoothTransformation);
    QPainter p(&canvas);
    const int x = (targetSize.width() - scaled.width()) / 2;
    const int y = (targetSize.height() - scaled.height()) / 2;
    p.drawImage(x, y, scaled);
    p.end();
    return canvas;
}

// Fast O(W*H) 3-pass separable sliding-window box blur approximating DWM's large-sigma
// Gaussian desktop blur on the 256x160 Mica texture (< 0.3ms total on wallpaper change).
void blurMicaImageInPlace(QImage &img, int radius)
{
    const int w = img.width();
    const int h = img.height();
    if (w <= 2 || h <= 2 || radius <= 0) {
        return;
    }
    const int r = std::min(radius, std::min(w - 1, h - 1));
    const int kernel = 2 * r + 1;
    std::vector<uint8_t> scratch(size_t(w) * size_t(h) * 4u);
    uint8_t *src = img.bits();
    const int stride = int(img.bytesPerLine());

    for (int pass = 0; pass < 3; ++pass) {
        // Horizontal pass: src -> scratch
        for (int y = 0; y < h; ++y) {
            const uint8_t *rowIn = src + y * stride;
            uint8_t *rowOut = scratch.data() + size_t(y) * size_t(w) * 4u;
            int sumR = 0;
            int sumG = 0;
            int sumB = 0;
            for (int k = -r; k <= r; ++k) {
                const int cx = std::clamp(k, 0, w - 1) * 4;
                sumR += rowIn[cx + 0];
                sumG += rowIn[cx + 1];
                sumB += rowIn[cx + 2];
            }
            for (int x = 0; x < w; ++x) {
                rowOut[x * 4 + 0] = uint8_t((sumR + kernel / 2) / kernel);
                rowOut[x * 4 + 1] = uint8_t((sumG + kernel / 2) / kernel);
                rowOut[x * 4 + 2] = uint8_t((sumB + kernel / 2) / kernel);
                rowOut[x * 4 + 3] = 255u;

                const int outIdx = std::clamp(x - r, 0, w - 1) * 4;
                const int inIdx = std::clamp(x + r + 1, 0, w - 1) * 4;
                sumR += int(rowIn[inIdx + 0]) - int(rowIn[outIdx + 0]);
                sumG += int(rowIn[inIdx + 1]) - int(rowIn[outIdx + 1]);
                sumB += int(rowIn[inIdx + 2]) - int(rowIn[outIdx + 2]);
            }
        }
        // Vertical pass: scratch -> src
        for (int x = 0; x < w; ++x) {
            int sumR = 0;
            int sumG = 0;
            int sumB = 0;
            for (int k = -r; k <= r; ++k) {
                const int cy = std::clamp(k, 0, h - 1);
                const uint8_t *px = scratch.data() + (size_t(cy) * size_t(w) + size_t(x)) * 4u;
                sumR += px[0];
                sumG += px[1];
                sumB += px[2];
            }
            for (int y = 0; y < h; ++y) {
                uint8_t *dstPx = src + y * stride + x * 4;
                dstPx[0] = uint8_t((sumR + kernel / 2) / kernel);
                dstPx[1] = uint8_t((sumG + kernel / 2) / kernel);
                dstPx[2] = uint8_t((sumB + kernel / 2) / kernel);
                dstPx[3] = 255u;

                const int outY = std::clamp(y - r, 0, h - 1);
                const int inY = std::clamp(y + r + 1, 0, h - 1);
                const uint8_t *pOut = scratch.data() + (size_t(outY) * size_t(w) + size_t(x)) * 4u;
                const uint8_t *pIn = scratch.data() + (size_t(inY) * size_t(w) + size_t(x)) * 4u;
                sumR += int(pIn[0]) - int(pOut[0]);
                sumG += int(pIn[1]) - int(pOut[1]);
                sumB += int(pIn[2]) - int(pOut[2]);
            }
        }
    }
}

class OverviewDockBackdropItem final : public QQuickItem
{
public:
    explicit OverviewDockBackdropItem(QQuickItem *parentItem)
        : QQuickItem(parentItem)
    {
        setFlag(QQuickItem::ItemHasContents, true);
        setAcceptedMouseButtons(Qt::NoButton);
        setEnabled(false);
        setZ(-1.0);
    }

    void setSliceImage(const QImage &image)
    {
        m_image = image;
        m_dirty = true;
        update();
    }

protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *) override
    {
        if (!window() || m_image.isNull() || width() <= 0.0 || height() <= 0.0) {
            delete oldNode;
            return nullptr;
        }
        auto *node = static_cast<QSGSimpleTextureNode *>(oldNode);
        if (!node) {
            node = new QSGSimpleTextureNode();
            node->setOwnsTexture(true);
            node->setFiltering(QSGTexture::Linear);
            m_dirty = true;
        }
        if (m_dirty || !node->texture()) {
            QSGTexture *tex = window()->createTextureFromImage(m_image);
            if (!tex) {
                delete node;
                return nullptr;
            }
            node->setTexture(tex);
            m_dirty = false;
        }
        node->setRect(boundingRect());
        return node;
    }

private:
    QImage m_image;
    bool m_dirty = true;
};

QQuickItem *findThumbnailForWindowId(QQuickItem *root, const QUuid &targetId)
{
    if (!root || targetId.isNull()) {
        return nullptr;
    }
    const QVariant prop = root->property("wId");
    if (prop.isValid() && prop.toUuid() == targetId) {
        return root;
    }
    const QList<QQuickItem *> children = root->childItems();
    for (QQuickItem *child : children) {
        if (QQuickItem *found = findThumbnailForWindowId(child, targetId)) {
            return found;
        }
    }
    return nullptr;
}

float d2dLumSrgb(float r, float g, float b)
{
    return 0.30f * r + 0.59f * g + 0.11f * b;
}

void clipColorSrgb(float &r, float &g, float &b)
{
    const float l = d2dLumSrgb(r, g, b);
    const float n = std::min({r, g, b});
    const float x = std::max({r, g, b});
    if (n < 0.0f && (l - n) > 1e-5f) {
        const float k = l / (l - n);
        r = l + (r - l) * k;
        g = l + (g - l) * k;
        b = l + (b - l) * k;
    }
    if (x > 1.0f && (x - l) > 1e-5f) {
        const float k = (1.0f - l) / (x - l);
        r = l + (r - l) * k;
        g = l + (g - l) * k;
        b = l + (b - l) * k;
    }
    r = std::clamp(r, 0.0f, 1.0f);
    g = std::clamp(g, 0.0f, 1.0f);
    b = std::clamp(b, 0.0f, 1.0f);
}

float acrylicGrainCpu(int x, int y)
{
    const double dotVal = double(x) * 0.06711056 + double(y) * 0.00583715;
    const double f1 = dotVal - std::floor(dotVal);
    const double prod = 52.9829189 * f1;
    return float((prod - std::floor(prod)) - 0.5);
}

// Precompute the exact pre-veil sRGB backdrop matching kAcrylicLuminosityFragmentShader so
// KWin's QuickSceneEffect (Win+Tab Overview) composites [backdrop + Dock WindowThumbnail] in
// its sRGB FBO to the exact same Taskbar Acrylic color without turning transparent or snapping.
QImage computeTaskbarOverviewPreVeil(const QImage &blurredRgba,
                                     bool darkMode,
                                     bool usesAccent,
                                     const QColor &accentColor)
{
    if (blurredRgba.isNull()) {
        return {};
    }
    QColor tintColor;
    float tintOpacity = 0.0f;
    float lumOpacity = 0.90f;
    constexpr float noiseStrength = 0.020f;
    if (usesAccent && accentColor.isValid()) {
        tintColor = accentColor;
        tintOpacity = 0.80f;
        lumOpacity = 0.80f;
    } else if (darkMode) {
        tintColor = QColor(0x20, 0x20, 0x20);
        tintOpacity = 0.50f;
        lumOpacity = 0.96f;
    } else {
        tintColor = QColor(0xF3, 0xF3, 0xF3);
        tintOpacity = 0.25f;
        lumOpacity = 0.90f;
    }

    const float tR = float(tintColor.redF());
    const float tG = float(tintColor.greenF());
    const float tB = float(tintColor.blueF());
    const float tLum = d2dLumSrgb(tR, tG, tB);

    const QColor veilColor = darkMode ? QColor(0x14, 0x14, 0x14) : QColor(0xF3, 0xF3, 0xF3);
    const float veilAlpha = darkMode ? 0.55f : 0.50f;
    const float vR = float(veilColor.redF());
    const float vG = float(veilColor.greenF());
    const float vB = float(veilColor.blueF());
    const float invOneMinusVeil = 1.0f / std::max(0.05f, 1.0f - veilAlpha);

    const int w = blurredRgba.width();
    const int h = blurredRgba.height();
    QImage out(w, h, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < h; ++y) {
        const uint8_t *srcRow = blurredRgba.constScanLine(y);
        auto *dstRow = reinterpret_cast<QRgb *>(out.scanLine(y));
        for (int x = 0; x < w; ++x) {
            const float bR = float(srcRow[x * 4 + 0]) / 255.0f;
            const float bG = float(srcRow[x * 4 + 1]) / 255.0f;
            const float bB = float(srcRow[x * 4 + 2]) / 255.0f;
            const float bLum = d2dLumSrgb(bR, bG, bB);
            const float targetLum = bLum + (tLum - bLum) * lumOpacity;
            float lR = bR + (targetLum - bLum);
            float lG = bG + (targetLum - bLum);
            float lB = bB + (targetLum - bLum);
            clipColorSrgb(lR, lG, lB);

            const float cR = lR + (tR - lR) * tintOpacity;
            const float cG = lG + (tG - lG) * tintOpacity;
            const float cB = lB + (tB - lB) * tintOpacity;
            // Match the WinUI AcrylicBrush noise OpacityEffect + SourceOver
            // graph, not an additive, doubled-amplitude grain.
            const float grain = acrylicGrainCpu(x, y) + 0.5f;
            const float oR = std::clamp(cR + (grain - cR) * noiseStrength, 0.0f, 1.0f);
            const float oG = std::clamp(cG + (grain - cG) * noiseStrength, 0.0f, 1.0f);
            const float oB = std::clamp(cB + (grain - cB) * noiseStrength, 0.0f, 1.0f);

            const float preR = std::clamp((oR - veilAlpha * vR) * invOneMinusVeil, 0.0f, 1.0f);
            const float preG = std::clamp((oG - veilAlpha * vG) * invOneMinusVeil, 0.0f, 1.0f);
            const float preB = std::clamp((oB - veilAlpha * vB) * invOneMinusVeil, 0.0f, 1.0f);
            dstRow[x] = qRgba(int(std::round(preR * 255.0f)),
                              int(std::round(preG * 255.0f)),
                              int(std::round(preB * 255.0f)),
                              255);
        }
    }
    return out;
}

} // namespace

bool WindowsModernCornersEffect::supported()
{
    return KWin::effects
        && KWin::effects->isOpenGLCompositing()
        && KWin::OffscreenEffect::supported();
}

WindowsModernCornersEffect::WindowsModernCornersEffect()
{
    m_shaders = std::make_unique<CornersShaderManager>();
    reloadAppearanceTokens();

    auto globals = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::NoGlobals);
    m_globalsWatcher = KConfigWatcher::create(globals);
    connect(m_globalsWatcher.data(),
            &KConfigWatcher::configChanged,
            this,
            [this](const KConfigGroup &group, const QByteArrayList &) {
                const QString name = group.name();
                if (name == u"General"_s
                    || name == u"WM"_s
                    || name == u"KDE"_s
                    || name == u"WindowsModernAccent"_s
                    || name == u"WindowsModernMaterial"_s
                    || name.startsWith(u"Colors:"_s)) {
                    reloadAppearanceTokens();
                    m_wallpaperDirty = true;
                    rebuildTaskbarOverviewImage();
                    if (!m_transparencyEnabled || !m_blurEnabled) {
                        cleanupOverviewDockBackdrops();
                    }
                    if (KWin::effects) {
                        KWin::effects->addRepaintFull();
                    }
                }
            });

    auto kwinCfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    m_kwinWatcher = KConfigWatcher::create(kwinCfg);
    connect(m_kwinWatcher.data(),
            &KConfigWatcher::configChanged,
            this,
            [this](const KConfigGroup &group, const QByteArrayList &) {
                if (group.name() == u"Plugins"_s) {
                    reloadAppearanceTokens();
                    refreshModalSmokeStates();
                    if (!m_transparencyEnabled || !m_blurEnabled) {
                        cleanupOverviewDockBackdrops();
                    }
                    if (KWin::effects) {
                        KWin::effects->addRepaintFull();
                    }
                }
            });

    auto appletsCfg = KSharedConfig::openConfig(
        QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"), KConfig::NoGlobals);
    m_appletsWatcher = KConfigWatcher::create(appletsCfg);
    connect(m_appletsWatcher.data(),
            &KConfigWatcher::configChanged,
            this,
            [this](const KConfigGroup &, const QByteArrayList &) {
                m_wallpaperDirty = true;
                if (KWin::effects) {
                    KWin::effects->addRepaintFull();
                }
            });

    if (!KWin::effects || !m_shaders->isValid()) {
        return;
    }

    connect(KWin::effects, &KWin::EffectsHandler::windowAdded,
            this, &WindowsModernCornersEffect::handleWindowAdded);
    connect(KWin::effects, &KWin::EffectsHandler::windowClosed,
            this, &WindowsModernCornersEffect::handleWindowClosed);
    connect(KWin::effects, &KWin::EffectsHandler::windowDeleted,
            this, &WindowsModernCornersEffect::handleWindowDeleted);
    connect(KWin::effects, &KWin::EffectsHandler::windowActivated,
            this, &WindowsModernCornersEffect::handleWindowActivated);
    connect(KWin::effects, &KWin::EffectsHandler::activeFullScreenEffectChanged,
            this, [this]() {
                if (!KWin::effects || !KWin::effects->hasActiveFullScreenEffect()) {
                    cleanupOverviewDockBackdrops();
                }
                if (KWin::effects) {
                    KWin::effects->addRepaintFull();
                }
            });

    const auto existing = KWin::effects->stackingOrder();
    for (KWin::EffectWindow *w : existing) {
        handleWindowAdded(w);
    }
    refreshModalSmokeStates();
}

WindowsModernCornersEffect::~WindowsModernCornersEffect()
{
    cleanupOverviewDockBackdrops();

    const auto connKeys = m_windowConnections.keys();
    for (KWin::EffectWindow *w : connKeys) {
        disconnectWindowSignals(w);
    }
    m_windowConnections.clear();

    const auto winKeys = m_windows.keys();
    for (KWin::EffectWindow *w : winKeys) {
        releaseWindowState(w);
    }
    m_windows.clear();

    const auto popupKeys = m_popups.keys();
    for (KWin::EffectWindow *w : popupKeys) {
        releasePopupState(w);
    }
    m_popups.clear();
    m_slidePopups.clear();
    m_popupCardsCache.clear();

    if (KWin::effects) {
        KWin::effects->makeOpenGLContextCurrent();
    }
    m_flyoutBackdrops.clear();
    m_blurFallbackFbo.reset();
    m_blurFallbackTex.reset();
    m_backdropFbo.reset();
    m_backdropTex.reset();
    m_taskbarWallpaperTex.reset();
    m_shaders.reset();
}

void WindowsModernCornersEffect::reconfigure(ReconfigureFlags flags)
{
    KWin::OffscreenEffect::reconfigure(flags);
    reloadAppearanceTokens();
    m_wallpaperDirty = true;

    const auto winKeys = m_windows.keys();
    for (KWin::EffectWindow *w : winKeys) {
        syncWindowState(w, false);
    }
    const auto popupKeys = m_popups.keys();
    for (KWin::EffectWindow *w : popupKeys) {
        syncPopupState(w);
    }
    if (KWin::effects) {
        for (KWin::EffectWindow *w : KWin::effects->stackingOrder()) {
            syncWindowState(w, false);
            syncPopupState(w);
            syncSlidePopupState(w);
            applyPopupForceBlurRole(w);
        }
    }
    refreshModalSmokeStates();
    if (KWin::effects) {
        KWin::effects->addRepaintFull();
    }
}

bool WindowsModernCornersEffect::isActive() const
{
    return m_shaders && m_shaders->isValid()
        && KWin::effects
        && !KWin::effects->isScreenLocked();
}

bool WindowsModernCornersEffect::blocksDirectScanout() const
{
    // Fullscreen windows are immediately unredirected so KWin's DRM/KMS backend
    // can engage zero-copy direct scanout on NVIDIA / AMD / Intel Wayland.
    return false;
}

int WindowsModernCornersEffect::requestedEffectChainPosition() const
{
    // Run after Blur (20) so KWin's Kawase-blurred backdrop is already in renderTarget
    // for our DirectComposition LuminosityBlend pass, and before screen-wide zoom/overview.
    return 75;
}

void WindowsModernCornersEffect::reloadAppearanceTokens()
{
    auto globals = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
    const KConfigGroup general(globals, QStringLiteral("General"));
    const QString scheme = general.readEntry(QStringLiteral("ColorScheme"), QString());

    if (scheme.contains(u"Light"_s, Qt::CaseInsensitive)) {
        m_darkMode = false;
    } else if (scheme.contains(u"Dark"_s, Qt::CaseInsensitive)) {
        m_darkMode = true;
    } else {
        const KConfigGroup winColors(globals, QStringLiteral("Colors:Window"));
        const QColor bg = parseConfigColor(winColors.readEntry(QStringLiteral("BackgroundNormal"), QString()));
        m_darkMode = !bg.isValid() || bg.lightness() < 128;
    }

    auto kwinCfg = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::CascadeConfig);
    const KConfigGroup plugins(kwinCfg, QStringLiteral("Plugins"));
    m_blurEnabled = plugins.readEntry(QStringLiteral("blurEnabled"), true);
    // KWin 6.8 ships the scripted "dialogparent" effect enabled by default; only engage our
    // compositor Smoke fallback when KWin's built-in dialogparent effect is disabled.
    m_smokeFallbackEnabled = !plugins.readEntry(QStringLiteral("dialogparentEnabled"), true);
    m_transparencyEnabled = !transparencyMarkerDisabled();

    // Exact Windows 11 26H2 neutral window frame strokes (shared with core/materials/window-frames.py).
    const QColor neutralActive = m_darkMode ? QColor(0x3F, 0x3F, 0x3F, 0xFF)
                                            : QColor(0xE5, 0xE5, 0xE5, 0xFF);
    m_inactiveBorderColor = m_darkMode ? QColor(0x2A, 0x2A, 0x2A, 0xFF)
                                       : QColor(0xD5, 0xD5, 0xD5, 0xFF);

    const KConfigGroup wmAccent(globals, QStringLiteral("WindowsModernAccent"));
    m_borderUsesAccent = wmAccent.readEntry(QStringLiteral("ShowAccentOnTitleBarsAndBorders"), false)
        || wmAccent.readEntry(QStringLiteral("BorderAccent"), false);
    m_taskbarUsesAccent = wmAccent.readEntry(QStringLiteral("ShowAccentOnStartAndTaskbar"), false)
        || wmAccent.readEntry(QStringLiteral("TaskbarAccent"), false);

    const QJsonObject accentRoot = QJsonDocument::fromJson(
        wmAccent.readEntry(QStringLiteral("Palette"), QString()).toUtf8()).object();
    const QJsonObject paletteShades = accentRoot.contains(u"palette"_s)
        ? accentRoot.value(u"palette"_s).toObject()
        : accentRoot;

    QColor accentColor = parseConfigColor(paletteShades.value(u"Accent"_s).toString());
    if (!accentColor.isValid()) {
        accentColor = parseConfigColor(paletteShades.value(u"accent"_s).toString());
    }
    if (!accentColor.isValid()) {
        accentColor = parseConfigColor(general.readEntry(QStringLiteral("AccentColor"), QString()));
    }
    if (!accentColor.isValid()) {
        const KConfigGroup selColors(globals, QStringLiteral("Colors:Selection"));
        accentColor = parseConfigColor(selColors.readEntry(QStringLiteral("BackgroundNormal"), QString()));
    }
    m_activeBorderColor = (m_borderUsesAccent && accentColor.isValid()) ? accentColor : neutralActive;

    // 26H2 TaskbarResources.xbf AccentAcrylicInAppFillColorBaseBrush:
    // Dark -> SystemAccentColorDark1, Light -> SystemAccentColorLight3 (TintOpacity=0.8, LumOpacity=0.8).
    const QString taskbarRole = m_darkMode ? u"AccentDark1"_s : u"AccentLight3"_s;
    QColor tbAccent = parseConfigColor(paletteShades.value(taskbarRole).toString());
    if (!tbAccent.isValid()) {
        tbAccent = accentColor;
    }
    m_taskbarAccentColor = tbAccent;
}

void WindowsModernCornersEffect::ensureWallpaperTexture()
{
    if (!m_wallpaperDirty) {
        return;
    }
    m_wallpaperDirty = false;

    if (!m_transparencyEnabled) {
        return;
    }

    const DiscoveredWallpaper wp = discoverDesktopWallpaper(m_darkMode);
    if (wp.path.isEmpty()) {
        m_taskbarWallpaperTex.reset();
        m_taskbarBlurredWallpaper = QImage();
        m_taskbarOverviewPreVeil = QImage();
        m_cachedWallpaperKey.clear();
        return;
    }

    double aspect = 16.0 / 10.0;
    if (KWin::effects && KWin::effects->activeScreen()) {
        const KWin::Rect outGeo = KWin::effects->activeScreen()->geometry();
        if (outGeo.width() > 0 && outGeo.height() > 0) {
            aspect = double(outGeo.width()) / double(outGeo.height());
        }
    }
    const int taskbarW = kTaskbarTextureWidth;
    const int taskbarH = std::clamp(int(std::round(double(taskbarW) / aspect)), 120, 360);

    const QFileInfo info(wp.path);
    const QString key = u"%1|%2|%3|%4|%5|%6x%7"_s
                            .arg(info.absoluteFilePath())
                            .arg(info.size())
                            .arg(info.lastModified().toMSecsSinceEpoch())
                            .arg(m_darkMode ? 1 : 0)
                            .arg(wp.fillMode)
                            .arg(taskbarW)
                            .arg(taskbarH);
    if (key == m_cachedWallpaperKey
        && m_taskbarWallpaperTex && !m_taskbarWallpaperTex->isNull()) {
        return;
    }

    QImageReader reader(wp.path);
    reader.setAutoTransform(true);
    const QSize origSize = reader.size();
    if (origSize.isValid() && (origSize.width() > 960 || origSize.height() > 640)) {
        reader.setScaledSize(origSize.scaled(QSize(960, 640), Qt::KeepAspectRatio));
    }
    const QImage decoded = reader.read();
    if (decoded.isNull()) {
        return;
    }

    QImage taskbarRgba = renderWallpaperForTarget(decoded, QSize(taskbarW, taskbarH), wp.fillMode);
    blurMicaImageInPlace(taskbarRgba, kTaskbarBlurRadius);
    m_taskbarBlurredWallpaper = taskbarRgba;
    rebuildTaskbarOverviewImage();

    auto uploadedTaskbar = KWin::GLTexture::upload(taskbarRgba);
    if (uploadedTaskbar && !uploadedTaskbar->isNull()) {
        uploadedTaskbar->setFilter(GL_LINEAR);
        uploadedTaskbar->setWrapMode(GL_CLAMP_TO_EDGE);
        m_taskbarWallpaperTex = std::move(uploadedTaskbar);
        m_cachedWallpaperKey = key;
    }
}

void WindowsModernCornersEffect::rebuildTaskbarOverviewImage()
{
    if (m_taskbarBlurredWallpaper.isNull()) {
        m_taskbarOverviewPreVeil = QImage();
        return;
    }
    m_taskbarOverviewPreVeil = computeTaskbarOverviewPreVeil(
        m_taskbarBlurredWallpaper, m_darkMode, m_taskbarUsesAccent, m_taskbarAccentColor);
    ++m_taskbarOverviewGeneration;
}

void WindowsModernCornersEffect::cleanupOverviewDockBackdrops()
{
    for (auto it = m_overviewDocks.begin(); it != m_overviewDocks.end(); ++it) {
        if (QQuickItem *backdrop = it->backdropItem.data()) {
            backdrop->setVisible(false);
            backdrop->setParentItem(nullptr);
            backdrop->deleteLater();
        }
        if (it->layerForced) {
            if (QQuickItem *thumb = it->thumbnailItem.data()) {
                if (QObject *layerObj = qvariant_cast<QObject *>(thumb->property("layer"))) {
                    layerObj->setProperty("enabled", it->savedLayerEnabled);
                }
            }
        }
    }
    m_overviewDocks.clear();
}

void WindowsModernCornersEffect::syncOverviewDockBackdrops()
{
    if (!KWin::effects || !m_transparencyEnabled || !m_blurEnabled) {
        if (!m_overviewDocks.isEmpty()) {
            cleanupOverviewDockBackdrops();
        }
        return;
    }

    auto *quickEffect = qobject_cast<KWin::QuickSceneEffect *>(KWin::effects->activeFullScreenEffect());
    if (!quickEffect || !quickEffect->isRunning()) {
        if (!m_overviewDocks.isEmpty()) {
            cleanupOverviewDockBackdrops();
        }
        return;
    }

    ensureWallpaperTexture();
    if (m_taskbarOverviewPreVeil.isNull() && !m_taskbarBlurredWallpaper.isNull()) {
        rebuildTaskbarOverviewImage();
    }
    if (m_taskbarOverviewPreVeil.isNull()) {
        return;
    }

    QSet<KWin::EffectWindow *> activeDocks;
    const auto allWindows = KWin::effects->stackingOrder();
    for (KWin::EffectWindow *w : allWindows) {
        if (!w || w->isDeleted() || !w->isDock() || !w->isVisible() || !w->screen()) {
            continue;
        }
        KWin::QuickSceneView *view = quickEffect->viewForScreen(w->screen());
        QQuickItem *rootItem = view ? view->rootItem() : nullptr;
        if (!rootItem) {
            continue;
        }
        auto existingOv = m_overviewDocks.find(w);
        QQuickItem *thumb = (existingOv != m_overviewDocks.end()
                             && existingOv->thumbnailItem
                             && existingOv->thumbnailItem->window() == view->window()
                             && existingOv->thumbnailItem->isVisible())
            ? existingOv->thumbnailItem.data()
            : findThumbnailForWindowId(rootItem, w->internalId());
        if (!thumb) {
            continue;
        }

        const KWin::Rect screenGeo = w->screen()->geometry();
        const KWin::RectF fg = w->frameGeometry();
        if (screenGeo.width() <= 0 || screenGeo.height() <= 0 || fg.width() < 2.0 || fg.height() < 2.0) {
            continue;
        }

        activeDocks.insert(w);
        OverviewDockAttachment &att = m_overviewDocks[w];
        const QRectF dockScreenRect(fg.left() - double(screenGeo.left()),
                                    fg.top() - double(screenGeo.top()),
                                    fg.width(),
                                    fg.height());

        const bool thumbChanged = (att.thumbnailItem.data() != thumb);
        if (thumbChanged) {
            if (QQuickItem *oldBackdrop = att.backdropItem.data()) {
                oldBackdrop->setVisible(false);
                oldBackdrop->setParentItem(nullptr);
                oldBackdrop->deleteLater();
            }
            if (att.layerForced) {
                if (QQuickItem *oldThumb = att.thumbnailItem.data()) {
                    if (QObject *layerObj = qvariant_cast<QObject *>(oldThumb->property("layer"))) {
                        layerObj->setProperty("enabled", att.savedLayerEnabled);
                    }
                }
            }
            att = OverviewDockAttachment{};
            att.thumbnailItem = thumb;
            if (QObject *layerObj = qvariant_cast<QObject *>(thumb->property("layer"))) {
                att.savedLayerEnabled = layerObj->property("enabled").toBool();
                if (!att.savedLayerEnabled) {
                    layerObj->setProperty("enabled", true);
                    att.layerForced = true;
                }
            }
            auto *backdrop = new OverviewDockBackdropItem(thumb);
            att.backdropItem = backdrop;
            QPointer<QQuickItem> guardedThumb(thumb);
            QPointer<OverviewDockBackdropItem> guardedBackdrop(backdrop);
            auto syncSize = [guardedThumb, guardedBackdrop]() {
                if (guardedThumb && guardedBackdrop) {
                    guardedBackdrop->setSize(QSizeF(guardedThumb->width(), guardedThumb->height()));
                }
            };
            connect(thumb, &QQuickItem::widthChanged, backdrop, syncSize);
            connect(thumb, &QQuickItem::heightChanged, backdrop, syncSize);
        }

        auto *backdrop = static_cast<OverviewDockBackdropItem *>(att.backdropItem.data());
        if (!backdrop) {
            continue;
        }
        backdrop->setPosition(QPointF(0.0, 0.0));
        backdrop->setSize(QSizeF(thumb->width(), thumb->height()));

        if (thumbChanged
            || att.appliedGeneration != m_taskbarOverviewGeneration
            || att.lastDockScreenRect != dockScreenRect) {
            const int imgW = m_taskbarOverviewPreVeil.width();
            const int imgH = m_taskbarOverviewPreVeil.height();
            const int sx0 = std::clamp(int(std::floor((dockScreenRect.left() / double(screenGeo.width())) * imgW)), 0, imgW - 1);
            const int sy0 = std::clamp(int(std::floor((dockScreenRect.top() / double(screenGeo.height())) * imgH)), 0, imgH - 1);
            const int sx1 = std::clamp(int(std::ceil((dockScreenRect.right() / double(screenGeo.width())) * imgW)), sx0 + 1, imgW);
            const int sy1 = std::clamp(int(std::ceil((dockScreenRect.bottom() / double(screenGeo.height())) * imgH)), sy0 + 1, imgH);
            QImage slice = m_taskbarOverviewPreVeil.copy(sx0, sy0, sx1 - sx0, sy1 - sy0);

            const bool floatingDock = (fg.width() < double(screenGeo.width()) - 4.0)
                && (fg.height() < double(screenGeo.height()) - 4.0);
            if (floatingDock) {
                const int targetW = std::max(2, int(std::round(fg.width())));
                const int targetH = std::max(2, int(std::round(fg.height())));
                QImage rounded(targetW, targetH, QImage::Format_ARGB32_Premultiplied);
                rounded.fill(Qt::transparent);
                QPainter p(&rounded);
                p.setRenderHint(QPainter::Antialiasing, true);
                QPainterPath clipPath;
                clipPath.addRoundedRect(QRectF(0.0, 0.0, targetW, targetH),
                                        kNormalCornerRadiusDip,
                                        kNormalCornerRadiusDip);
                p.setClipPath(clipPath);
                p.drawImage(QRectF(0.0, 0.0, targetW, targetH), slice);
                p.end();
                slice = std::move(rounded);
            }

            backdrop->setSliceImage(slice);
            att.lastDockScreenRect = dockScreenRect;
            att.appliedGeneration = m_taskbarOverviewGeneration;
        }
    }

    for (auto it = m_overviewDocks.begin(); it != m_overviewDocks.end();) {
        if (!activeDocks.contains(it.key())) {
            if (QQuickItem *backdrop = it->backdropItem.data()) {
                backdrop->setVisible(false);
                backdrop->setParentItem(nullptr);
                backdrop->deleteLater();
            }
            if (it->layerForced) {
                if (QQuickItem *thumb = it->thumbnailItem.data()) {
                    if (QObject *layerObj = qvariant_cast<QObject *>(thumb->property("layer"))) {
                        layerObj->setProperty("enabled", it->savedLayerEnabled);
                    }
                }
            }
            it = m_overviewDocks.erase(it);
        } else {
            ++it;
        }
    }
}

bool WindowsModernCornersEffect::ensureBackdropScratch(int widthPx, int heightPx)
{
    const int reqW = std::clamp(widthPx, 1, 8192);
    const int reqH = std::clamp(heightPx, 1, 8192);

    if (m_backdropTex && !m_backdropTex->isNull() && m_backdropFbo && m_backdropFbo->valid()
        && m_backdropTex->width() >= reqW && m_backdropTex->height() >= reqH) {
        return true;
    }

    // Grow in 128px quanta so popup animations never reallocate GPU storage frame-to-frame.
    const int curW = (m_backdropTex && !m_backdropTex->isNull()) ? m_backdropTex->width() : 0;
    const int curH = (m_backdropTex && !m_backdropTex->isNull()) ? m_backdropTex->height() : 0;
    const int allocW = std::min(8192, std::max(curW, ((reqW + 127) / 128) * 128));
    const int allocH = std::min(8192, std::max(curH, ((reqH + 127) / 128) * 128));

    m_backdropFbo.reset();
    m_backdropTex.reset();

    // Allocate floating-point GL_RGBA16F first so KWin 6.8 Wayland linear-nit renderTargets
    // (0..203+ nits) are never clamped at 1.0 during glBlitFramebuffer; fall back to GL_RGBA8.
    auto tex = KWin::GLTexture::allocate(GL_RGBA16F, QSize(allocW, allocH), 1);
    if (!tex || tex->isNull()) {
        tex = KWin::GLTexture::allocate(GL_RGBA8, QSize(allocW, allocH), 1);
    }
    if (!tex || tex->isNull()) {
        return false;
    }
    tex->setFilter(GL_LINEAR);
    tex->setWrapMode(GL_CLAMP_TO_EDGE);

    auto fbo = std::make_unique<KWin::GLFramebuffer>(tex.get());
    if (!fbo->valid()) {
        return false;
    }

    // Explicitly zero the newly allocated FBO once so recycled NVIDIA VRAM pages
    // can never leak into unwritten sub-regions.
    const GLboolean scissorWasEnabled = glIsEnabled(GL_SCISSOR_TEST);
    if (scissorWasEnabled) {
        glDisable(GL_SCISSOR_TEST);
    }
    KWin::GLFramebuffer::pushFramebuffer(fbo.get());
    glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    KWin::GLFramebuffer::popFramebuffer();
    if (scissorWasEnabled) {
        glEnable(GL_SCISSOR_TEST);
    }

    m_backdropTex = std::move(tex);
    m_backdropFbo = std::move(fbo);
    return true;
}

bool WindowsModernCornersEffect::ensureBlurFallbackScratch(int widthPx, int heightPx)
{
    const int reqW = std::clamp(widthPx, 1, 1024);
    const int reqH = std::clamp(heightPx, 1, 1024);

    if (m_blurFallbackTex && !m_blurFallbackTex->isNull()
        && m_blurFallbackFbo && m_blurFallbackFbo->valid()
        && m_blurFallbackTex->width() >= reqW
        && m_blurFallbackTex->height() >= reqH) {
        return true;
    }

    const int curW = (m_blurFallbackTex && !m_blurFallbackTex->isNull()) ? m_blurFallbackTex->width() : 0;
    const int curH = (m_blurFallbackTex && !m_blurFallbackTex->isNull()) ? m_blurFallbackTex->height() : 0;
    const int allocW = std::min(1024, std::max(curW, ((reqW + 63) / 64) * 64));
    const int allocH = std::min(1024, std::max(curH, ((reqH + 63) / 64) * 64));

    m_blurFallbackFbo.reset();
    m_blurFallbackTex.reset();

    auto tex = KWin::GLTexture::allocate(GL_RGBA16F, QSize(allocW, allocH), 1);
    if (!tex || tex->isNull()) {
        tex = KWin::GLTexture::allocate(GL_RGBA8, QSize(allocW, allocH), 1);
    }
    if (!tex || tex->isNull()) {
        return false;
    }
    tex->setFilter(GL_LINEAR);
    tex->setWrapMode(GL_CLAMP_TO_EDGE);

    auto fbo = std::make_unique<KWin::GLFramebuffer>(tex.get());
    if (!fbo->valid()) {
        return false;
    }

    const GLboolean scissorWasEnabled = glIsEnabled(GL_SCISSOR_TEST);
    if (scissorWasEnabled) {
        glDisable(GL_SCISSOR_TEST);
    }
    KWin::GLFramebuffer::pushFramebuffer(fbo.get());
    glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    KWin::GLFramebuffer::popFramebuffer();
    if (scissorWasEnabled) {
        glEnable(GL_SCISSOR_TEST);
    }

    m_blurFallbackTex = std::move(tex);
    m_blurFallbackFbo = std::move(fbo);
    return true;
}

void WindowsModernCornersEffect::refreshModalSmokeStates()
{
    if (!KWin::effects) {
        return;
    }

    QSet<KWin::EffectWindow *> dimmedParents;
    if (m_smokeFallbackEnabled) {
        const auto all = KWin::effects->stackingOrder();
        for (KWin::EffectWindow *w : all) {
            if (!w || w->isDeleted() || w->isMinimized() || !w->isVisible() || !w->isModal()) {
                continue;
            }
            const auto parents = w->mainWindows();
            for (KWin::EffectWindow *parent : parents) {
                if (parent && !parent->isDeleted() && parent != w) {
                    dimmedParents.insert(parent);
                }
            }
        }
    }

    for (auto it = m_windows.begin(); it != m_windows.end(); ++it) {
        KWin::EffectWindow *w = it.key();
        if (!w || w->isDeleted()) {
            continue;
        }
        const float wanted = dimmedParents.contains(w) ? 1.0f : 0.0f;
        if (std::abs(it->targetSmokeWeight - wanted) > 0.01f) {
            it->targetSmokeWeight = wanted;
            syncWindowState(w, false);
            w->addRepaintFull();
        }
    }
}

bool WindowsModernCornersEffect::shouldManageWindow(const KWin::EffectWindow *w) const
{
    if (!w || !w->isManaged()) {
        return false;
    }

    // Strictly exclude taskbar/docks, desktop, lock screen, splash, OSD, notifications,
    // applet popups (Start, Search, Quick Settings, Notification Center), context/dropdown/popup
    // menus, tooltips, comboboxes, DND icons, input methods, and outlines from OffscreenEffect.
    if (w->isDesktop()
        || w->isDock()
        || w->isSplash()
        || w->isLockScreen()
        || w->isOutline()
        || w->isOnScreenDisplay()
        || w->isNotification()
        || w->isCriticalNotification()
        || w->isAppletPopup()
        || w->isPopupWindow()
        || w->isPopupMenu()
        || w->isDropdownMenu()
        || w->isMenu()
        || w->isTooltip()
        || w->isComboBox()
        || w->isDNDIcon()
        || w->isInputMethod()) {
        return false;
    }

    const QString cls = w->windowClass().toLower();
    if (cls.contains(u"kscreenlocker"_s)
        || cls.contains(u"ksplash"_s)
        || cls.contains(u"xwaylandvideobridge"_s)) {
        return false;
    }

    // Exclude frameless plasmashell/kwin shell overlays (Start, Win+V, Win+R, Alt+Tab, Task View,
    // Snap Assist/SnapBar) while keeping decorated normal/dialog windows such as Desktop Settings.
    if ((cls.contains(u"plasmashell"_s) || cls.contains(u"org.kde.kwin"_s)) && !w->hasDecoration()) {
        return false;
    }

    if (!w->isNormalWindow() && !w->isDialog() && !w->isUtility() && !w->isToolbar()) {
        return false;
    }

    const KWin::RectF fg = w->frameGeometry();
    if (fg.width() < 32.0 || fg.height() < 32.0) {
        return false;
    }

    return true;
}

bool WindowsModernCornersEffect::hasClientSideBufferMargin(const KWin::EffectWindow *w) const
{
    if (!w) {
        return false;
    }
    const KWin::RectF fg = w->frameGeometry();
    const KWin::RectF bg = w->bufferGeometry();
    if (fg.isEmpty() || bg.isEmpty()) {
        return false;
    }
    // Wayland CSD popups (e.g. GTK3/GTK4/Libadwaita popovers via xdg_surface.set_window_geometry)
    // expand bufferGeometry beyond frameGeometry to carry their own client-side drop shadows.
    return (fg.left() - bg.left()) > 1.5
        || (bg.right() - fg.right()) > 1.5
        || (fg.top() - bg.top()) > 1.5
        || (bg.bottom() - fg.bottom()) > 1.5;
}

bool WindowsModernCornersEffect::hasTranslucentUnfilledBuffer(const KWin::EffectWindow *w) const
{
    if (!w || w->hasDecoration()) {
        return false;
    }
    const KWin::Window *kw = w->window();
    const KWin::SurfaceItem *item = kw ? kw->surfaceItem() : nullptr;
    if (!item || !item->hasAlphaChannel()) {
        return false;
    }
    const KWin::RectF itemRect = item->rect();
    if (itemRect.width() < 4.0 || itemRect.height() < 4.0) {
        return false;
    }

    auto fillsItemBounds = [&itemRect](const KWin::RectF &r, double tol) -> bool {
        return !r.isEmpty()
            && (r.left() - itemRect.left()) <= tol
            && (itemRect.right() - r.right()) <= tol
            && (r.top() - itemRect.top()) <= tol
            && (itemRect.bottom() - r.bottom()) <= tol;
    };

    const KWin::RegionF opaqueReg = item->opaque();
    if (!opaqueReg.isEmpty() && fillsItemBounds(opaqueReg.boundingRect(), 2.0)) {
        return false;
    }

    if (const KWin::SurfaceInterface *surf = w->surface()) {
        const KWin::RegionF blurReg = surf->blurRegion();
        if (!blurReg.isEmpty() && fillsItemBounds(blurReg.boundingRect(), 4.0)) {
            return false;
        }
    }

    // Translucent ARGB frameless clients without a full-frame opaque or blur region (e.g.
    // Electron `frame: false, transparent: true` apps such as LX Music / WeChat / QQ / floating
    // lyrics, or Qt WA_TranslucentBackground CSD cards) carry their own inner rounded card and
    // CSS/client drop-shadow padding inside frameGeometry.
    return true;
}

bool WindowsModernCornersEffect::isClientSidePopupApp(const KWin::EffectWindow *w) const
{
    if (!w) {
        return false;
    }
    const auto cachedIt = m_clientPopupCache.constFind(w);
    if (cachedIt != m_clientPopupCache.constEnd()) {
        return cachedIt.value() > 0;
    }

    auto cacheAndReturn = [this, w](bool excluded) -> bool {
        if (!w->isDeleted()) {
            m_clientPopupCache.insert(w, excluded ? int8_t(1) : int8_t(0));
        }
        return excluded;
    };

    auto matchesSelfDrawnPopupFamily = [](const QString &ident) -> bool {
        if (ident.isEmpty()) {
            return false;
        }
        static constexpr std::array<QLatin1StringView, 34> kFamilies = {
            QLatin1StringView("firefox"),
            QLatin1StringView("mozilla"),
            QLatin1StringView("gecko"),
            QLatin1StringView("librewolf"),
            QLatin1StringView("waterfox"),
            QLatin1StringView("floorp"),
            QLatin1StringView("zen"),
            QLatin1StringView("palemoon"),
            QLatin1StringView("thunderbird"),
            QLatin1StringView("navigator"),
            QLatin1StringView("chromium"),
            QLatin1StringView("chrome"),
            QLatin1StringView("brave"),
            QLatin1StringView("vivaldi"),
            QLatin1StringView("microsoft-edge"),
            QLatin1StringView("opera"),
            QLatin1StringView("electron"),
            QLatin1StringView("cef"),
            QLatin1StringView("webview"),
            QLatin1StringView("webkit"),
            QLatin1StringView("vesktop"),
            QLatin1StringView("discord"),
            QLatin1StringView("slack"),
            QLatin1StringView("spotify"),
            QLatin1StringView("telegram"),
            QLatin1StringView("ayugram"),
            QLatin1StringView("clash"),
            QLatin1StringView("obsidian"),
            QLatin1StringView("gimp"),
            QLatin1StringView("inkscape"),
            QLatin1StringView("blender"),
            QLatin1StringView("codium"),
            QLatin1StringView("antigravity"),
            QLatin1StringView("cursor"),
        };
        for (const QLatin1StringView token : kFamilies) {
            if (ident.contains(token, Qt::CaseInsensitive)) {
                return true;
            }
        }
        return ident.compare(QLatin1StringView("code"), Qt::CaseInsensitive) == 0
            || ident.startsWith(QLatin1StringView("code "), Qt::CaseInsensitive)
            || ident.endsWith(QLatin1StringView(" code"), Qt::CaseInsensitive)
            || ident.contains(QLatin1StringView(".code"), Qt::CaseInsensitive);
    };

    auto windowMatchesFamily = [&matchesSelfDrawnPopupFamily](const KWin::EffectWindow *cand) -> bool {
        if (!cand) {
            return false;
        }
        if (matchesSelfDrawnPopupFamily(cand->windowClass())) {
            return true;
        }
        if (const KWin::Window *kw = cand->window()) {
            if (matchesSelfDrawnPopupFamily(kw->resourceClass())
                || matchesSelfDrawnPopupFamily(kw->resourceName())
                || matchesSelfDrawnPopupFamily(kw->desktopFileName())) {
                return true;
            }
        }
        return false;
    };

    auto windowIsKdeShell = [](const KWin::EffectWindow *cand) -> bool {
        if (!cand) {
            return false;
        }
        if (cand->isDock() || cand->isDesktop() || cand->isAppletPopup()) {
            return true;
        }
        const QString c = cand->windowClass();
        if (c.contains(QLatin1StringView("plasmashell"), Qt::CaseInsensitive)
            || c.contains(QLatin1StringView("krunner"), Qt::CaseInsensitive)
            || c.contains(QLatin1StringView("kded"), Qt::CaseInsensitive)
            || c.contains(QLatin1StringView("polkit"), Qt::CaseInsensitive)
            || c.contains(QLatin1StringView("org.kde."), Qt::CaseInsensitive)) {
            return true;
        }
        if (const KWin::Window *kw = cand->window()) {
            const QString df = kw->desktopFileName();
            if (df.contains(QLatin1StringView("org.kde."), Qt::CaseInsensitive)
                || df.contains(QLatin1StringView("plasmashell"), Qt::CaseInsensitive)) {
                return true;
            }
        }
        return false;
    };

    // Walk the full transientFor() chain up to the root XdgToplevelWindow because Wayland
    // xdg_popup surfaces carry no app_id of their own (and submenus parent to parent popups).
    bool anyKdeShell = false;
    const KWin::EffectWindow *rootParent = nullptr;
    const KWin::EffectWindow *cur = w;
    for (int hop = 0; cur && hop < 8; ++hop) {
        if (windowMatchesFamily(cur)) {
            return true;
        }
        if (windowIsKdeShell(cur)) {
            anyKdeShell = true;
        }
        const KWin::EffectWindow *next = const_cast<KWin::EffectWindow *>(cur)->transientFor();
        if (!next || next == cur || next == w) {
            break;
        }
        rootParent = next;
        cur = next;
    }

    // Native Wayland CSD clients (such as GTK4/Libadwaita or custom CSD apps whose root toplevel
    // has no server-side KWin decoration and whose popup requests no org_kde_kwin_blur region)
    // render their own rounded popover card and client-side shadow margin inside the buffer.
    if (!w->isX11Client() && rootParent && !anyKdeShell) {
        const KWin::SurfaceInterface *surf = w->surface();
        const bool hasBlur = surf && !surf->blurRegion().isEmpty();
        if (!hasBlur && !rootParent->hasDecoration()) {
            return cacheAndReturn(true);
        }
    }

    return cacheAndReturn(false);
}

namespace
{
// Only the actual Plasma OSD shares our shell dialog material. Other apps
// can supply their own OSD roles and must keep their original surfaces.
bool isPlasmaOsd(const KWin::EffectWindow *w)
{
    const auto *kw = w && w->isOnScreenDisplay() ? w->window() : nullptr;
    if (!kw) return false;
    const QString cls = kw->resourceClass();
    const QString desktop = kw->desktopFileName();
    return cls.compare(QLatin1StringView("plasmashell"), Qt::CaseInsensitive) == 0
        || cls.compare(QLatin1StringView("org.kde.plasmashell"), Qt::CaseInsensitive) == 0
        || desktop.compare(QLatin1StringView("org.kde.plasmashell"), Qt::CaseInsensitive) == 0
        || desktop.compare(QLatin1StringView("plasmashell"), Qt::CaseInsensitive) == 0;
}

// The Wayland input-panel role is distinct from Qt menus. Fcitx5's X11
// candidate window uses _NET_WM_WINDOW_TYPE_COMBO and WM_CLASS=fcitx.
bool isInputMethodPopup(const KWin::EffectWindow *w)
{
    if (!w)
        return false;
    if (w->isInputMethod())
        return true;
    const bool popup = w->isPopupWindow() || w->isPopupMenu() || w->isDropdownMenu()
        || w->isMenu() || w->isComboBox() || w->isTooltip();
    if (!popup)
        return false;
    const auto isFcitx = [](const KWin::EffectWindow *candidate) {
        const auto *kw = candidate ? candidate->window() : nullptr;
        if (!kw)
            return false;
        const QString cls = kw->resourceClass();
        return cls.compare(QLatin1StringView("fcitx"), Qt::CaseInsensitive) == 0
            || cls.compare(QLatin1StringView("fcitx5"), Qt::CaseInsensitive) == 0
            || cls.compare(QLatin1StringView("org.fcitx.fcitx5"), Qt::CaseInsensitive) == 0;
    };
    if (isFcitx(w))
        return true;
    const auto *owner = const_cast<KWin::EffectWindow *>(w)->transientFor();
    return owner && owner != w && (owner->isInputMethod() || isFcitx(owner));
}

// Merge connected scanline bands from a surface blurRegion (tolerating <= 1.5 DIP
// rounded-corner raster steps while keeping >= 8 DIP gaps between cards separate).
std::vector<KWin::RectF> mergeBlurClusters(const KWin::RegionF &blurReg, const QPointF &surfOffset)
{
    std::vector<KWin::RectF> clusters;
    const auto bands = blurReg.rects();
    if (bands.size() == 1) {
        if (!bands.front().isEmpty()) {
            clusters.push_back(bands.front().translated(surfOffset));
        }
        return clusters;
    }
    clusters.reserve(4);
    for (const KWin::RectF &rawBand : bands) {
        if (rawBand.isEmpty()) {
            continue;
        }
        const KWin::RectF rect = rawBand.translated(surfOffset);
        bool merged = false;
        for (KWin::RectF &cluster : clusters) {
            if (cluster.adjusted(-1.5, -1.5, 1.5, 1.5).intersects(rect)) {
                cluster |= rect;
                merged = true;
                break;
            }
        }
        if (!merged) {
            clusters.push_back(rect);
        }
    }
    for (size_t i = 0; i < clusters.size(); ++i) {
        for (size_t j = i + 1; j < clusters.size();) {
            if (clusters[i].adjusted(-1.5, -1.5, 1.5, 1.5).intersects(clusters[j])) {
                clusters[i] |= clusters[j];
                clusters.erase(clusters.begin() + ptrdiff_t(j));
            } else {
                ++j;
            }
        }
    }
    return clusters;
}

// In-process KWin QML script windows (PlasmaCore.Window / QQuickWindow, such as
// CaptionSnapPicker with Qt.Popup) own their nine-patch dialogs/background.svg
// frame and outer shadow margins inside internalWindow(), unlike KWin's own
// QWidget-backed UserActionsMenu (QMenu).
bool isInternalQuickWindow(const KWin::EffectWindow *w)
{
    const QWindow *iw = w ? w->internalWindow() : nullptr;
    return qobject_cast<const QQuickWindow *>(iw) != nullptr;
}

bool isShellFlyoutPopup(const KWin::EffectWindow *w)
{
    return w && w->isAppletPopup()
        && !w->isDock()
        && !w->isDesktop()
        && !w->isNotification()
        && !w->isCriticalNotification()
        && !isPlasmaOsd(w)
        && !w->isTooltip()
        && !isInputMethodPopup(w)
        && !isInternalQuickWindow(w);
}

void inferShellFlyoutSlide(const KWin::EffectWindow *w, int *outLocation, int *outOffset)
{
    int bestLoc = static_cast<int>(KWin::SlideInterface::Bottom);
    int bestOffset = 48;
    if (!w || !KWin::effects) {
        *outLocation = bestLoc;
        *outOffset = bestOffset;
        return;
    }
    const KWin::RectF screenGeo = KWin::effects->clientArea(KWin::FullScreenArea, w);
    const KWin::RectF fg = w->frameGeometry();
    double bestDist = 1e9;
    bool foundDock = false;
    const auto stack = KWin::effects->stackingOrder();
    for (const KWin::EffectWindow *cand : stack) {
        if (!cand || cand->isDeleted() || !cand->isVisible() || !cand->isDock()) {
            continue;
        }
        const KWin::RectF dg = cand->frameGeometry();
        if (dg.isEmpty() || !dg.intersects(screenGeo.adjusted(-2.0, -2.0, 2.0, 2.0))) {
            continue;
        }
        const bool horizontal = dg.width() >= dg.height();
        int loc = static_cast<int>(KWin::SlideInterface::Bottom);
        int off = 0;
        double dist = 0.0;
        if (horizontal) {
            if (dg.center().y() <= screenGeo.center().y()) {
                loc = static_cast<int>(KWin::SlideInterface::Top);
                off = std::max(0, int(std::round(dg.bottom() - screenGeo.top())));
                dist = std::abs(fg.top() - dg.bottom());
            } else {
                loc = static_cast<int>(KWin::SlideInterface::Bottom);
                off = std::max(0, int(std::round(screenGeo.bottom() - dg.top())));
                dist = std::abs(dg.top() - fg.bottom());
            }
        } else {
            if (dg.center().x() <= screenGeo.center().x()) {
                loc = static_cast<int>(KWin::SlideInterface::Left);
                off = std::max(0, int(std::round(dg.right() - screenGeo.left())));
                dist = std::abs(fg.left() - dg.right());
            } else {
                loc = static_cast<int>(KWin::SlideInterface::Right);
                off = std::max(0, int(std::round(screenGeo.right() - dg.left())));
                dist = std::abs(dg.left() - fg.right());
            }
        }
        if (!foundDock || dist < bestDist) {
            foundDock = true;
            bestDist = dist;
            bestLoc = loc;
            bestOffset = off;
        }
    }
    *outLocation = bestLoc;
    *outOffset = bestOffset;
}
} // namespace

bool WindowsModernCornersEffect::isFramelessMenuOrTipPopup(const KWin::EffectWindow *w) const
{
    if (!w || !w->window() || w->hasDecoration() || w->isFullScreen()
        || isInternalQuickWindow(w)) {
        return false;
    }
    if (w->isDesktop() || w->isDock() || w->isAppletPopup()
        || w->isNotification() || w->isCriticalNotification() || w->isOnScreenDisplay()
        || w->isSplash() || w->isLockScreen() || w->isOutline()
        || w->isDNDIcon()) {
        return false;
    }
    if (isInputMethodPopup(w))
        return true;
    // On Wayland, Qt QMenu / PlasmaExtras.Menu / QComboBox popups (including the taskbar
    // right-click context menu) are KWin::XdgPopupWindow instances where isPopupWindow() is
    // true while X11-style windowType() predicates (isPopupMenu/isDropdownMenu/isMenu) are false.
    return w->isPopupMenu() || w->isDropdownMenu() || w->isMenu()
        || w->isComboBox() || w->isTooltip() || w->isPopupWindow();
}

bool WindowsModernCornersEffect::shouldManageFramelessPopup(const KWin::EffectWindow *w) const
{
    if (!w || w->isDeleted() || !isFramelessMenuOrTipPopup(w) || isPlasmaSvgTooltip(w)) {
        return false;
    }
    const KWin::RectF fg = w->frameGeometry();
    if (fg.width() < 16.0 || fg.height() < 16.0) {
        return false;
    }
    if (hasClientSideBufferMargin(w)
        || (!isInputMethodPopup(w) && isClientSidePopupApp(w))) {
        return false;
    }
    // Exclude any multi-card split-blur window or wrapper window whose single blur card sits
    // recessed inside large transparent outer margins, so setBorderRadius & ThemeShadow apply
    // exclusively to single full-bleed menu/tooltip popups.
    if (const KWin::SurfaceInterface *surf = w->surface()) {
        const KWin::RegionF blurReg = surf->blurRegion();
        if (!blurReg.isEmpty()) {
            const std::vector<KWin::RectF> clusters =
                mergeBlurClusters(blurReg, w->bufferGeometry().topLeft() - fg.topLeft());
            if (clusters.size() > 1) {
                return false;
            }
            if (clusters.size() == 1) {
                const KWin::RectF &card = clusters.front();
                if (card.left() > 4.0 || card.top() > 4.0
                    || (fg.width() - card.right()) > 4.0
                    || (fg.height() - card.bottom()) > 4.0) {
                    return false;
                }
            }
            return true;
        }
    }
    return true;
}

bool WindowsModernCornersEffect::shouldApplyAcrylicPass(const KWin::EffectWindow *w) const
{
    // Input methods own their background, shadow, blur hint and input region.
    // A second Acrylic veil would expose the rectangular corners of their
    // transparent margins. Let KWin clip the client's own blur instead.
    if (!w || !m_transparencyEnabled || !m_blurEnabled || isInputMethodPopup(w)
        || isInternalQuickWindow(w)) {
        return false;
    }
    if (w->isDesktop() || w->isSplash() || w->isLockScreen()
        || w->isOutline() || w->isDNDIcon()) {
        return false;
    }
    if (m_windows.contains(const_cast<KWin::EffectWindow *>(w))) {
        return false;
    }
    // Check cheap O(1) window-type predicates before walking transientFor() / app families.
    if (w->isDock()) {
        return true;
    }
    if (w->isOnScreenDisplay()) {
        return isPlasmaOsd(w) && !hasClientSideBufferMargin(w);
    }
    const bool candidateSurface = w->isAppletPopup()
        || w->isNotification()
        || w->isCriticalNotification()
        || w->isPopupWindow()
        || w->isPopupMenu()
        || w->isDropdownMenu()
        || w->isMenu()
        || w->isComboBox()
        || w->isTooltip()
        || (!w->hasDecoration() && w->windowClass().contains(QLatin1StringView("plasmashell"), Qt::CaseInsensitive));
    if (!candidateSurface) {
        return false;
    }
    return !hasClientSideBufferMargin(w) && !isClientSidePopupApp(w);
}

void WindowsModernCornersEffect::applyPopupForceBlurRole(KWin::EffectWindow *w) const
{
    if (!w || w->isDeleted() || isInputMethodPopup(w) || isInternalQuickWindow(w)) {
        return;
    }
    const bool hasSlideOnShowHide = !w->isDock() && !w->isDesktop()
        && w->surface() && w->surface()->slideOnShowHide() != nullptr;
    if (w->isAppletPopup()
        || w->isNotification()
        || w->isCriticalNotification()
        || hasSlideOnShowHide
        || w->isPopupWindow()
        || w->isPopupMenu()
        || w->isDropdownMenu()
        || w->isMenu()
        || w->isComboBox()
        || w->isTooltip()) {
        const bool excluded = !w->isAppletPopup()
            && !w->isNotification()
            && !w->isCriticalNotification()
            && !hasSlideOnShowHide
            && (hasClientSideBufferMargin(w) || isClientSidePopupApp(w));
        const bool force = !excluded && m_transparencyEnabled && m_blurEnabled;
        const QVariant role = force ? QVariant(true) : QVariant();
        if (w->data(KWin::WindowForceBlurRole) != role) {
            w->setData(KWin::WindowForceBlurRole, role);
        }
    }
}

QVector4D WindowsModernCornersEffect::computeTargetRadiiDip(const KWin::EffectWindow *w) const
{
    if (!w || w->isFullScreen()) {
        return QVector4D(0.0f, 0.0f, 0.0f, 0.0f);
    }

    const KWin::Window *kw = w->window();
    if (kw) {
        if (kw->maximizeMode() == KWin::MaximizeFull) {
            return QVector4D(0.0f, 0.0f, 0.0f, 0.0f);
        }
        // Native Aero Snap / QuickTile or KWin custom tile: flatten corners to 0 DIP.
        if (kw->quickTileMode() != KWin::QuickTileMode(KWin::QuickTileFlag::None)
            || kw->tile() != nullptr) {
            return QVector4D(0.0f, 0.0f, 0.0f, 0.0f);
        }
    }

    const float baseRadius = (w->isUtility() || w->isToolbar())
        ? kUtilityCornerRadiusDip
        : kNormalCornerRadiusDip;

    if (kw) {
        if ((kw->maximizeMode() & KWin::MaximizeVertical)
            || (kw->maximizeMode() & KWin::MaximizeHorizontal)) {
            return QVector4D(0.0f, 0.0f, 0.0f, 0.0f);
        }
    }

    // Snap Layouts places tiled zones via explicit frameGeometry without a KWin::Tile.
    // When not actively being dragged by the user, if a window's frame sits flush against
    // at least two edges of its screen work-area, flatten corners like 26H2 Snap Groups.
    if (!w->isUserMove() && KWin::effects) {
        const KWin::RectF fg = w->frameGeometry();
        const KWin::RectF work = KWin::effects->clientArea(KWin::MaximizeArea, w);
        if (work.width() > 0.0 && work.height() > 0.0) {
            const bool flushLeft = std::abs(fg.left() - work.left()) <= kSnapEdgeToleranceDip;
            const bool flushRight = std::abs(fg.right() - work.right()) <= kSnapEdgeToleranceDip;
            const bool flushTop = std::abs(fg.top() - work.top()) <= kSnapEdgeToleranceDip;
            const bool flushBottom = std::abs(fg.bottom() - work.bottom()) <= kSnapEdgeToleranceDip;
            const int flushCount = int(flushLeft) + int(flushRight) + int(flushTop) + int(flushBottom);
            if (flushCount >= 2) {
                return QVector4D(0.0f, 0.0f, 0.0f, 0.0f);
            }
        }
    }

    return QVector4D(baseRadius, baseRadius, baseRadius, baseRadius);
}

bool WindowsModernCornersEffect::needsFramelessAnalyticalShadow(const KWin::EffectWindow *w) const
{
    if (!w || w->hasDecoration() || w->isFullScreen()) {
        return false;
    }
    if (const KWin::Window *kw = w->window()) {
        if (kw->shadow() != nullptr) {
            return false;
        }
    }
    if (hasClientSideBufferMargin(w)) {
        return false;
    }
    if (!m_popups.contains(const_cast<KWin::EffectWindow *>(w)) && hasTranslucentUnfilledBuffer(w)) {
        return false;
    }
    const KWin::RectF fg = w->frameGeometry();
    const KWin::RectF eg = w->expandedGeometry();
    const bool hasExteriorMargin =
        (fg.left() - eg.left()) > 1.5
        || (eg.right() - fg.right()) > 1.5
        || (fg.top() - eg.top()) > 1.5
        || (eg.bottom() - fg.bottom()) > 1.5;
    return !hasExteriorMargin;
}

KWin::RectF WindowsModernCornersEffect::framelessShadowLogicalRect(const KWin::EffectWindow *w) const
{
    const KWin::RectF fg = w->frameGeometry();
    const bool isMenu = !w->isTooltip()
        && m_popups.contains(const_cast<KWin::EffectWindow *>(w));
    const double pad = double(isMenu ? kMenuShadowSpreadDip : kShadowSpreadDip) + 2.0;
    const double offY = double(isMenu ? kMenuShadowOffsetYDip : kFramelessShadowOffsetYDip);
    // Cover the +-6 DIP directional menu open reveal so concurrent taskbar repaints
    // never leave an outer 6 DIP shadow strip behind.
    const double slidePadY = (isMenu && !w->isDeleted()) ? 6.0 : 0.0;
    return fg.adjusted(-pad, -(pad - offY + slidePadY), pad, pad + offY + slidePadY);
}

void WindowsModernCornersEffect::syncWindowState(KWin::EffectWindow *w, bool immediate)
{
    if (!w || w->isDeleted()) {
        return;
    }
    if (!shouldManageWindow(w)) {
        if (m_windows.contains(w)) {
            releaseWindowState(w);
            m_windows.remove(w);
        }
        return;
    }

    TrackedWindowState &state = m_windows[w];
    const QVector4D desiredRadii = computeTargetRadiiDip(w);
    const float desiredActive = (KWin::effects && KWin::effects->activeWindow() == w) ? 1.0f : 0.0f;
    const bool animDisabled = !KWin::effects
        || !KWin::effects->animationsSupported()
        || KWin::effects->animationTimeFactor() <= 0.0;

    state.targetRadiiDip = desiredRadii;
    state.targetActiveWeight = desiredActive;
    if (!state.initialized || immediate || animDisabled) {
        state.currentRadiiDip = desiredRadii;
        state.currentActiveWeight = desiredActive;
        state.currentSmokeWeight = state.targetSmokeWeight;
        state.initialized = true;
    }

    const bool hasCorners = !radiiAllZero(state.targetRadiiDip) || !radiiAllZero(state.currentRadiiDip);
    const bool hasSmoke = state.targetSmokeWeight > 0.01f || state.currentSmokeWeight > 0.01f;
    const bool translucentUnfilled = hasTranslucentUnfilledBuffer(w);
    const bool wantRedirect = !w->isFullScreen() && (hasCorners || hasSmoke);

    KWin::Window *kw = w->window();
    if (wantRedirect) {
        if (!state.redirected) {
            redirect(w);
            setShader(w, m_shaders->windowShader());
            state.redirected = true;
        }
        if (kw) {
            if (!state.radiusOverridden) {
                state.savedBorderRadius = kw->borderRadius();
                state.radiusOverridden = true;
            }
            // Do not pre-clip translucent self-shadowed CSD buffers in ItemRendererOpenGL;
            // kWindowFragmentShader already rounds full-bleed opaque corners (alpha >= 0.75)
            // while passing client-drawn CSS shadows and floating overlays through intact.
            const KWin::BorderRadius br = (w->hasDecoration() || !translucentUnfilled)
                ? KWin::BorderRadius(state.currentRadiiDip.x(),
                                     state.currentRadiiDip.y(),
                                     state.currentRadiiDip.w(),
                                     state.currentRadiiDip.z())
                : state.savedBorderRadius;
            if (kw->borderRadius() != br) {
                kw->setBorderRadius(br);
            }
        }
    } else {
        if (state.redirected) {
            unredirect(w);
            state.redirected = false;
        }
        if (kw && state.radiusOverridden) {
            kw->setBorderRadius(state.savedBorderRadius);
        }
    }

    const bool wasFramelessShadow = state.hasFramelessShadow;
    const bool wantFramelessShadow = wantRedirect && hasCorners && needsFramelessAnalyticalShadow(w);
    if (wasFramelessShadow && !wantFramelessShadow && KWin::effects && !state.lastShadowRepaintRect.isEmpty()) {
        KWin::effects->addRepaint(state.lastShadowRepaintRect);
        state.lastShadowRepaintRect = KWin::RectF();
    }
    state.hasFramelessShadow = wantFramelessShadow;

    // Never force compositor blur on normal/frameless application windows that did not commit
    // their own org_kde_kwin_blur region; doing so turns transparent CSD shadow padding into a
    // frosted-glass frame.
    const bool clientRequestedBlur = w->surface() && !w->surface()->blurRegion().isEmpty();
    const bool wantForceBlur = wantFramelessShadow && clientRequestedBlur
        && m_transparencyEnabled && m_blurEnabled;
    if (wantForceBlur) {
        w->setData(KWin::WindowForceBlurRole, QVariant(true));
        state.forceBlurOverridden = true;
    } else if (state.forceBlurOverridden) {
        w->setData(KWin::WindowForceBlurRole, QVariant());
        state.forceBlurOverridden = false;
    }

    if (!wasFramelessShadow && wantFramelessShadow && KWin::effects) {
        KWin::effects->addRepaint(framelessShadowLogicalRect(w));
    }
}

void WindowsModernCornersEffect::releaseWindowState(KWin::EffectWindow *w)
{
    auto it = m_windows.find(w);
    if (it == m_windows.end()) {
        return;
    }
    if (it->redirected && w) {
        unredirect(w);
        it->redirected = false;
    }
    if (it->forceBlurOverridden && w && !w->isDeleted()) {
        w->setData(KWin::WindowForceBlurRole, QVariant());
        it->forceBlurOverridden = false;
    }
    if (it->radiusOverridden && w && !w->isDeleted()) {
        if (KWin::Window *kw = w->window()) {
            kw->setBorderRadius(it->savedBorderRadius);
        }
        it->radiusOverridden = false;
    }
    if (it->hasFramelessShadow && KWin::effects && !it->lastShadowRepaintRect.isEmpty()) {
        KWin::effects->addRepaint(it->lastShadowRepaintRect);
    }
}

void WindowsModernCornersEffect::syncPopupState(KWin::EffectWindow *w)
{
    if (!w || w->isDeleted()) {
        return;
    }
    if (!shouldManageFramelessPopup(w)) {
        if (m_popups.contains(w)) {
            releasePopupState(w);
            m_popups.remove(w);
        }
        return;
    }

    TrackedPopupState &state = m_popups[w];
    const bool wasAnalyticalShadow = state.hasAnalyticalShadow;
    state.radiusDip = w->isTooltip() ? kKvantumTooltipRadiusDip : kNormalCornerRadiusDip;
    // A Fcitx5 theme can include a shadow in its own surface buffer, which
    // cannot be inferred from Window::shadow(). Never add a second one.
    const bool wantShadow = !isInputMethodPopup(w) && needsFramelessAnalyticalShadow(w);
    if (wasAnalyticalShadow && !wantShadow && KWin::effects && !state.lastShadowRepaintRect.isEmpty()) {
        KWin::effects->addRepaint(state.lastShadowRepaintRect);
        state.lastShadowRepaintRect = KWin::RectF();
    }
    state.hasAnalyticalShadow = wantShadow;
    if (!wasAnalyticalShadow && wantShadow && KWin::effects) {
        KWin::effects->addRepaint(framelessShadowLogicalRect(w));
    }

    if (KWin::Window *kw = w->window()) {
        if (!state.radiusOverridden) {
            state.savedBorderRadius = kw->borderRadius();
            state.radiusOverridden = true;
        }
        const KWin::BorderRadius br = isInputMethodPopup(w) && !state.savedBorderRadius.isNull()
            ? state.savedBorderRadius
            : KWin::BorderRadius(state.radiusDip, state.radiusDip, state.radiusDip, state.radiusDip);
        if (kw->borderRadius() != br) {
            kw->setBorderRadius(br);
            w->addRepaintFull();
        }
    }
}

void WindowsModernCornersEffect::releasePopupState(KWin::EffectWindow *w)
{
    auto it = m_popups.find(w);
    if (it == m_popups.end()) {
        return;
    }
    if (it->radiusOverridden && w && !w->isDeleted()) {
        if (KWin::Window *kw = w->window()) {
            kw->setBorderRadius(it->savedBorderRadius);
        }
        it->radiusOverridden = false;
    }
    if (it->hasAnalyticalShadow && KWin::effects && !it->lastShadowRepaintRect.isEmpty()) {
        KWin::effects->addRepaint(it->lastShadowRepaintRect);
    }
}

void WindowsModernCornersEffect::syncSlidePopupState(KWin::EffectWindow *w)
{
    if (!w || w->isDeleted()) {
        return;
    }
    if (w->isDock() || w->isDesktop()) {
        m_slidePopups.remove(w);
        return;
    }
    const auto supersedeClosingFlyouts = [this, w]() {
        if (w->isNotification() || w->isCriticalNotification()
            || isPlasmaOsd(w) || w->isTooltip()) {
            return;
        }
        for (auto sit = m_slidePopups.begin(); sit != m_slidePopups.end(); ++sit) {
            KWin::EffectWindow *oldW = sit.key();
            if (oldW && oldW != w && oldW->isDeleted()
                && !oldW->isNotification() && !oldW->isCriticalNotification()
                && !isPlasmaOsd(oldW) && !oldW->isTooltip()
                && !sit->supersededByNewPopup) {
                sit->supersededByNewPopup = true;
                oldW->addRepaintFull();
                if (KWin::effects) {
                    KWin::effects->addRepaint(oldW->expandedGeometry());
                    if (!sit->lastSlideRepaintRect.isEmpty()) {
                        KWin::effects->addRepaint(sit->lastSlideRepaintRect);
                    }
                }
            }
        }
    };

    if (const KWin::SurfaceInterface *surf = w->surface()) {
        if (const KWin::SlideInterface *slide = surf->slideOnShowHide()) {
            const bool wasTracked = m_slidePopups.contains(w);
            TrackedSlidePopupState &state = m_slidePopups[w];
            state.location = static_cast<int>(slide->location());
            state.offset = slide->offset();
            state.hasExplicitSlide = true;
            state.supersededByNewPopup = false;
            state.slideCompleted = false;
            if (!wasTracked) {
                supersedeClosingFlyouts();
            }
            return;
        }
    }

    // Auto-enroll shell AppletPopups (Start, Search, Quick Settings, Bluetooth/Wi-Fi/Volume,
    // Notification Center, Overflow) on Frame 0 even if Wayland committed the initial buffer
    // before org_kde_kwin_slide arrived, preventing fadingpopups from fading them translucent.
    if (isShellFlyoutPopup(w)) {
        const bool wasTracked = m_slidePopups.contains(w);
        TrackedSlidePopupState &state = m_slidePopups[w];
        if (!wasTracked || !state.hasExplicitSlide) {
            int inferredLoc = state.location;
            int inferredOff = state.offset;
            inferShellFlyoutSlide(w, &inferredLoc, &inferredOff);
            state.location = inferredLoc;
            state.offset = inferredOff;
        }
        if (!wasTracked) {
            state.supersededByNewPopup = false;
            state.slideCompleted = false;
            supersedeClosingFlyouts();
        }
    }
    // Never erase w from m_slidePopups when slideOnShowHide() clears to nullptr:
    // on Wayland, PlasmaQuick::Dialog::event(QEvent::Hide) resets KWindowEffects::slideWindow
    // immediately before windowClosed(), while !w->isDeleted() is still true. Retaining the
    // last slide edge/offset until handleWindowDeleted(w) guarantees every closing shell flyout
    // slides out at 100% Acrylic opacity instead of falling back to fadingpopups' 600 ms fade.
}

void WindowsModernCornersEffect::disconnectWindowSignals(KWin::EffectWindow *w)
{
    auto it = m_windowConnections.find(w);
    if (it == m_windowConnections.end()) {
        return;
    }
    const QList<QMetaObject::Connection> conns = std::move(*it);
    m_windowConnections.erase(it);
    for (const QMetaObject::Connection &conn : conns) {
        QObject::disconnect(conn);
    }
}

void WindowsModernCornersEffect::handleWindowAdded(KWin::EffectWindow *w)
{
    if (!w || !w->window() || w->isDeleted()) {
        return;
    }
    if (!m_windowConnections.contains(w)) {
        QPointer<KWin::EffectWindow> guardedW(w);
        QPointer<KWin::Window> guardedKw(w->window());
        auto isLive = [this, guardedW, guardedKw]() -> bool {
            return guardedW && guardedKw
                && m_windowConnections.contains(guardedW.data())
                && !guardedW->isDeleted()
                && !guardedKw->isDeleted();
        };

        QList<QMetaObject::Connection> conns;
        conns.reserve(14);
        auto onGeom = [this, guardedW, isLive]() {
            if (isLive()) {
                handleWindowGeometryChanged(guardedW.data());
            }
        };
        auto onModalOrMin = [this, isLive]() {
            if (isLive()) {
                refreshModalSmokeStates();
            }
        };

        conns.append(connect(w, &KWin::EffectWindow::windowFullScreenChanged, this, onGeom));
        conns.append(connect(w, &KWin::EffectWindow::windowMaximizedStateChanged, this,
                             [onGeom](KWin::EffectWindow *, bool, bool) { onGeom(); }));
        conns.append(connect(w, &KWin::EffectWindow::windowFrameGeometryChanged, this,
                             [onGeom](KWin::EffectWindow *, const KWin::RectF &) { onGeom(); }));
        conns.append(connect(w, &KWin::EffectWindow::windowExpandedGeometryChanged, this, onGeom));
        conns.append(connect(w, &KWin::EffectWindow::windowDecorationChanged, this, onGeom));
        conns.append(connect(w, &KWin::EffectWindow::windowFinishUserMovedResized, this, onGeom));
        conns.append(connect(w, &KWin::EffectWindow::windowStartUserMovedResized, this, onGeom));
        conns.append(connect(w, &KWin::EffectWindow::windowModalityChanged, this,
                             [onModalOrMin](KWin::EffectWindow *) { onModalOrMin(); }));
        conns.append(connect(w, &KWin::EffectWindow::minimizedChanged, this,
                             [onModalOrMin](KWin::EffectWindow *) { onModalOrMin(); }));
        conns.append(connect(w, &QObject::destroyed, this, [this, w]() {
            disconnectWindowSignals(w);
        }));

        if (KWin::Window *kw = w->window()) {
            conns.append(connect(kw, &KWin::Window::quickTileModeChanged, this, onGeom));
            conns.append(connect(kw, &KWin::Window::shadowChanged, this, onGeom));
            conns.append(connect(kw, &KWin::Window::bufferGeometryChanged, this,
                                 [onGeom](const KWin::RectF &) { onGeom(); }));
            conns.append(connect(kw, &KWin::Window::clientGeometryChanged, this,
                                 [onGeom](const KWin::RectF &) { onGeom(); }));
            conns.append(connect(kw, &QObject::destroyed, this, [this, w]() {
                disconnectWindowSignals(w);
            }));
        }
        if (KWin::SurfaceInterface *surf = w->surface()) {
            conns.append(connect(surf, &KWin::SurfaceInterface::opaqueChanged, this,
                                 [onGeom](const KWin::RegionF &) { onGeom(); }));
            conns.append(connect(surf, &KWin::SurfaceInterface::blurChanged, this,
                                 [this, guardedW, isLive]() {
                                     if (isLive()) {
                                         KWin::EffectWindow *ew = guardedW.data();
                                         m_clientPopupCache.remove(ew);
                                         syncWindowState(ew, false);
                                         syncPopupState(ew);
                                         applyPopupForceBlurRole(ew);
                                         ew->addRepaintFull();
                                         if (m_popups.contains(ew) && KWin::effects) {
                                             KWin::effects->addRepaint(framelessShadowLogicalRect(ew));
                                         }
                                     }
                                 }));
            conns.append(connect(surf, &KWin::SurfaceInterface::slideOnShowHideChanged, this,
                                 [this, guardedW, isLive]() {
                                     if (isLive()) {
                                         KWin::EffectWindow *ew = guardedW.data();
                                         syncSlidePopupState(ew);
                                         applyPopupForceBlurRole(ew);
                                     }
                                 }));
        }
        m_windowConnections.insert(w, std::move(conns));
    }

    syncWindowState(w, true);
    syncPopupState(w);
    syncSlidePopupState(w);
    applyPopupForceBlurRole(w);
    if (m_slidePopups.contains(w) && !w->isNotification() && !w->isCriticalNotification()
        && !isPlasmaOsd(w) && !w->isTooltip()) {
        for (auto sit = m_slidePopups.begin(); sit != m_slidePopups.end(); ++sit) {
            KWin::EffectWindow *oldW = sit.key();
            if (oldW && oldW != w && oldW->isDeleted()
                && !oldW->isNotification() && !oldW->isCriticalNotification()
                && !isPlasmaOsd(oldW) && !oldW->isTooltip()
                && !sit->supersededByNewPopup) {
                sit->supersededByNewPopup = true;
                oldW->addRepaintFull();
                if (KWin::effects) {
                    KWin::effects->addRepaint(oldW->expandedGeometry());
                    if (!sit->lastSlideRepaintRect.isEmpty()) {
                        KWin::effects->addRepaint(sit->lastSlideRepaintRect);
                    }
                }
            }
        }
    }
    if (m_popups.contains(w) && !w->isTooltip() && !isInputMethodPopup(w)) {
        // Match Windows 11 26H2 single-instance MenuFlyout behavior: when a new menu opens,
        // mark any already-closed (isDeleted) menu still lingering in KWin fadingpopups'
        // 600 ms tail as superseded so drawWindow skips painting it immediately.
        // Never call oldW->setData(WindowClosedGrabRole, ...) on an isDeleted() window:
        // cancelling fadingpopups' animation synchronously drops the last EffectWindowDeletedRef
        // and frees oldW mid-signal while subsequent scripted effects (scale/fade) are still
        // iterating EffectsHandler::windowDataChanged.
        for (auto pit = m_popups.begin(); pit != m_popups.end(); ++pit) {
            KWin::EffectWindow *oldW = pit.key();
            if (oldW && oldW != w && oldW->isDeleted() && !oldW->isTooltip()
                && !isInputMethodPopup(oldW) && !pit->supersededByNewMenu) {
                pit->supersededByNewMenu = true;
                oldW->addRepaintFull();
                if (KWin::effects) {
                    if (!pit->lastShadowRepaintRect.isEmpty()) {
                        KWin::effects->addRepaint(pit->lastShadowRepaintRect);
                    }
                    KWin::effects->addRepaint(framelessShadowLogicalRect(oldW));
                }
            }
        }
    }
    if (w->isModal()) {
        refreshModalSmokeStates();
    }
}

void WindowsModernCornersEffect::handleWindowClosed(KWin::EffectWindow *w)
{
    if (!w) {
        return;
    }
    disconnectWindowSignals(w);
    // Once a Wayland popup closes (w->isDeleted(), w->surface() == nullptr), its rounded
    // SurfaceInterface::blurRegion() is gone; clear WindowForceBlurRole immediately so KWin's
    // BlurEffect never blurs the 90-degree rectangular frameGeometry() during FadeEffect while
    // renderAcrylicBackdrop's rounded-SDF m_blurFallbackFbo handles closing Acrylic smoothly.
    auto it = m_windows.find(w);
    if (it != m_windows.end()) {
        if (it->forceBlurOverridden) {
            w->setData(KWin::WindowForceBlurRole, QVariant());
            it->forceBlurOverridden = false;
        }
        if (it->hasFramelessShadow && KWin::effects) {
            const KWin::RectF curShadow = framelessShadowLogicalRect(w);
            if (!it->lastShadowRepaintRect.isEmpty()) {
                KWin::effects->addRepaint(it->lastShadowRepaintRect);
            }
            KWin::effects->addRepaint(curShadow);
            it->lastShadowRepaintRect = curShadow;
        }
    }
    auto pit = m_popups.find(w);
    if (pit != m_popups.end()) {
        if (!w->data(KWin::WindowForceBlurRole).isNull()) {
            w->setData(KWin::WindowForceBlurRole, QVariant());
        }
        if (pit->hasAnalyticalShadow && KWin::effects) {
            const KWin::RectF curShadow = framelessShadowLogicalRect(w);
            if (!pit->lastShadowRepaintRect.isEmpty()) {
                KWin::effects->addRepaint(pit->lastShadowRepaintRect);
            }
            KWin::effects->addRepaint(curShadow);
            pit->lastShadowRepaintRect = curShadow;
        }
    } else if ((m_slidePopups.contains(w) || m_popupCardsCache.contains(w))
               && !w->data(KWin::WindowForceBlurRole).isNull()) {
        // On Wayland, KF6WindowSystemKWaylandPlugin resets org_kde_kwin_blur on
        // QWaylandWindow::surfaceDestroyed() right before windowClosed, causing KWin's
        // BlurEffect to erase w from BlurEffect::m_windows. Clear WindowForceBlurRole and
        // let renderAcrylicBackdrop's rounded-SDF pyramid blur render every slide-out frame.
        w->setData(KWin::WindowForceBlurRole, QVariant());
    }
    refreshModalSmokeStates();
}

void WindowsModernCornersEffect::handleWindowDeleted(KWin::EffectWindow *w)
{
    disconnectWindowSignals(w);
    auto ovIt = m_overviewDocks.find(w);
    if (ovIt != m_overviewDocks.end()) {
        if (QQuickItem *backdrop = ovIt->backdropItem.data()) {
            backdrop->setVisible(false);
            backdrop->setParentItem(nullptr);
            backdrop->deleteLater();
        }
        if (ovIt->layerForced) {
            if (QQuickItem *thumb = ovIt->thumbnailItem.data()) {
                if (QObject *layerObj = qvariant_cast<QObject *>(thumb->property("layer"))) {
                    layerObj->setProperty("enabled", ovIt->savedLayerEnabled);
                }
            }
        }
        m_overviewDocks.erase(ovIt);
    }
    auto it = m_windows.find(w);
    if (it != m_windows.end()) {
        if (it->hasFramelessShadow && KWin::effects && !it->lastShadowRepaintRect.isEmpty()) {
            KWin::effects->addRepaint(it->lastShadowRepaintRect);
        }
        m_windows.erase(it);
    }
    auto pit = m_popups.find(w);
    if (pit != m_popups.end()) {
        if (pit->hasAnalyticalShadow && KWin::effects && !pit->lastShadowRepaintRect.isEmpty()) {
            KWin::effects->addRepaint(pit->lastShadowRepaintRect);
        }
        m_popups.erase(pit);
    }
    auto sit = m_slidePopups.find(w);
    if (sit != m_slidePopups.end()) {
        if (KWin::effects && !sit->lastSlideRepaintRect.isEmpty()) {
            KWin::effects->addRepaint(sit->lastSlideRepaintRect);
        }
        m_slidePopups.erase(sit);
    }
    m_popupCardsCache.remove(w);
    if (m_flyoutBackdrops.contains(w)) {
        if (KWin::effects) {
            KWin::effects->makeOpenGLContextCurrent();
        }
        m_flyoutBackdrops.remove(w);
    }
    m_clientPopupCache.remove(w);
    refreshModalSmokeStates();
}

void WindowsModernCornersEffect::handleWindowActivated(KWin::EffectWindow *active)
{
    for (auto it = m_windows.begin(); it != m_windows.end(); ++it) {
        KWin::EffectWindow *w = it.key();
        if (!w || w->isDeleted()) {
            continue;
        }
        const float wanted = (w == active) ? 1.0f : 0.0f;
        if (std::abs(it->targetActiveWeight - wanted) > 0.01f) {
            syncWindowState(w, false);
            if (it->hasFramelessShadow && KWin::effects) {
                KWin::effects->addRepaint(framelessShadowLogicalRect(w));
            } else {
                w->addRepaintFull();
            }
        }
    }
}

void WindowsModernCornersEffect::handleWindowGeometryChanged(KWin::EffectWindow *w)
{
    if (!w || w->isDeleted()) {
        return;
    }
    const auto prevIt = m_windows.constFind(w);
    const auto prevPop = m_popups.constFind(w);
    KWin::RectF prevShadowRect;
    if (prevIt != m_windows.constEnd() && prevIt->hasFramelessShadow) {
        prevShadowRect = prevIt->lastShadowRepaintRect;
    } else if (prevPop != m_popups.constEnd() && prevPop->hasAnalyticalShadow) {
        prevShadowRect = prevPop->lastShadowRepaintRect;
    }
    const QVector4D prevTarget = (prevIt != m_windows.constEnd()) ? prevIt->targetRadiiDip : QVector4D();

    syncWindowState(w, false);
    syncPopupState(w);

    if (!prevShadowRect.isEmpty() && KWin::effects) {
        KWin::effects->addRepaint(prevShadowRect);
    }

    const auto nextIt = m_windows.constFind(w);
    if (nextIt != m_windows.constEnd()) {
        if (nextIt->hasFramelessShadow && KWin::effects) {
            const KWin::RectF curShadow = framelessShadowLogicalRect(w);
            if (curShadow != prevShadowRect) {
                KWin::effects->addRepaint(curShadow);
            }
        }
        if (!radiiNearlyEqual(prevTarget, nextIt->targetRadiiDip)) {
            w->addRepaintFull();
        }
    }
    const auto nextPop = m_popups.constFind(w);
    if (nextPop != m_popups.constEnd() && nextPop->hasAnalyticalShadow && KWin::effects) {
        const KWin::RectF curShadow = framelessShadowLogicalRect(w);
        if (curShadow != prevShadowRect) {
            KWin::effects->addRepaint(curShadow);
        }
    }
}

void WindowsModernCornersEffect::prePaintScreen(KWin::ScreenPrePaintData &data)
{
    ensureWallpaperTexture();
    if (KWin::effects && (KWin::effects->hasActiveFullScreenEffect() || !m_overviewDocks.isEmpty())) {
        syncOverviewDockBackdrops();
    }

    const auto now = std::chrono::steady_clock::now();
    double dtMs = 16.0;
    if (m_hasTick) {
        dtMs = std::chrono::duration<double, std::milli>(now - m_lastTick).count();
        dtMs = std::clamp(dtMs, 0.5, 100.0);
    }
    m_lastTick = now;

    const double factor = KWin::effects ? KWin::effects->animationTimeFactor() : 1.0;
    const double durationMs = kTransitionDurationMs * std::max(0.0, factor);
    bool anyAnimating = false;

    auto expandShadowRingDamage = [&data](const KWin::RectF &fg, const KWin::RectF &shadowRect, double maxR) {
        const KWin::Rect aligned = shadowRect.toAlignedRect();
        if (!data.paint.isEmpty() && data.paint.intersects(aligned)) {
            const double inset = maxR + 2.0;
            const KWin::Rect interiorSafe = (fg.width() > 2.0 * inset && fg.height() > 2.0 * inset)
                ? fg.adjusted(inset, inset, -inset, -inset).toRect()
                : KWin::Rect();
            if (!interiorSafe.isEmpty() && interiorSafe.contains(data.paint.boundingRect())) {
                return;
            }
            const KWin::Region ringRegion = interiorSafe.isEmpty()
                ? KWin::Region(aligned)
                : (KWin::Region(aligned) - interiorSafe);
            if (data.paint.intersects(ringRegion)) {
                data.paint += ringRegion;
            }
        }
    };

    for (auto it = m_windows.begin(); it != m_windows.end(); ++it) {
        KWin::EffectWindow *w = it.key();
        if (!w || !w->isVisible()) {
            continue;
        }
        if (w->isDeleted()) {
            if (it->redirected && it->hasFramelessShadow && !radiiAllZero(it->currentRadiiDip)) {
                const KWin::RectF shadowRect = framelessShadowLogicalRect(w);
                it->lastShadowRepaintRect = shadowRect;
                // KWin's FadeEffect schedules per-frame close repaints via WindowItem::m_repaints
                // (expandedGeometry == frameGeometry for shadowless windows), which is not in
                // ScreenPrePaintData::paint yet; unconditionally include shadowRect while closing
                // so the outer 14 DIP shadow ring fades in lockstep without freezing on screen.
                data.paint += KWin::Region(shadowRect.toAlignedRect());
            }
            continue;
        }

        // XWayland / Wayland frameless clients may attach their first ARGB8888 GraphicsBuffer
        // after windowAdded without emitting a geometry signal; skip SSD windows (already have decoration).
        if (!w->hasDecoration()) {
            const bool liveHasCorners = !radiiAllZero(it->targetRadiiDip) || !radiiAllZero(it->currentRadiiDip);
            const bool liveWantShadow = !w->isFullScreen() && liveHasCorners && needsFramelessAnalyticalShadow(w);
            if (liveWantShadow != it->hasFramelessShadow) {
                syncWindowState(w, false);
            }
        }

        const bool radiiDiff = !radiiNearlyEqual(it->currentRadiiDip, it->targetRadiiDip);
        const bool activeDiff = std::abs(it->currentActiveWeight - it->targetActiveWeight) > 0.01f;
        const bool smokeDiff = std::abs(it->currentSmokeWeight - it->targetSmokeWeight) > 0.01f;
        if (radiiDiff || activeDiff || smokeDiff) {
            if (durationMs <= 1.0) {
                it->currentRadiiDip = it->targetRadiiDip;
                it->currentActiveWeight = it->targetActiveWeight;
                it->currentSmokeWeight = it->targetSmokeWeight;
            } else {
                const float step = float(std::min(1.0, dtMs / durationMs));
                const auto moveTowards = [](float cur, float tgt, float maxDelta) {
                    const float diff = tgt - cur;
                    return (std::abs(diff) <= maxDelta) ? tgt : (cur + std::copysign(maxDelta, diff));
                };
                const float rStep = step * kNormalCornerRadiusDip;
                it->currentRadiiDip.setX(moveTowards(it->currentRadiiDip.x(), it->targetRadiiDip.x(), rStep));
                it->currentRadiiDip.setY(moveTowards(it->currentRadiiDip.y(), it->targetRadiiDip.y(), rStep));
                it->currentRadiiDip.setZ(moveTowards(it->currentRadiiDip.z(), it->targetRadiiDip.z(), rStep));
                it->currentRadiiDip.setW(moveTowards(it->currentRadiiDip.w(), it->targetRadiiDip.w(), rStep));
                it->currentActiveWeight = moveTowards(it->currentActiveWeight, it->targetActiveWeight, step);
                it->currentSmokeWeight = moveTowards(it->currentSmokeWeight, it->targetSmokeWeight, step);
                if (radiiNearlyEqual(it->currentRadiiDip, it->targetRadiiDip)) {
                    it->currentRadiiDip = it->targetRadiiDip;
                }
                if (std::abs(it->currentActiveWeight - it->targetActiveWeight) <= 0.01f) {
                    it->currentActiveWeight = it->targetActiveWeight;
                }
                if (std::abs(it->currentSmokeWeight - it->targetSmokeWeight) <= 0.01f) {
                    it->currentSmokeWeight = it->targetSmokeWeight;
                }
            }

            if (radiiDiff || smokeDiff) {
                syncWindowState(w, false);
            }

            const bool stillAnimating = !radiiNearlyEqual(it->currentRadiiDip, it->targetRadiiDip)
                || std::abs(it->currentActiveWeight - it->targetActiveWeight) > 0.01f
                || std::abs(it->currentSmokeWeight - it->targetSmokeWeight) > 0.01f;
            if (stillAnimating) {
                anyAnimating = true;
                if (!radiiDiff && !smokeDiff && KWin::effects) {
                    // Pure active-focus border/shadow transition: damage only the border + shadow ring
                    // rather than re-shading the entire interior client surface.
                    const KWin::RectF fg = w->frameGeometry();
                    const KWin::Rect outer = (it->hasFramelessShadow ? framelessShadowLogicalRect(w) : w->expandedGeometry()).toAlignedRect();
                    const double maxR = double(std::max({it->currentRadiiDip.x(), it->currentRadiiDip.y(),
                                                         it->currentRadiiDip.z(), it->currentRadiiDip.w()})) + 2.0;
                    if (fg.width() > 2.0 * maxR && fg.height() > 2.0 * maxR) {
                        const KWin::Rect inner = fg.adjusted(maxR, maxR, -maxR, -maxR).toRect();
                        KWin::effects->addRepaint(KWin::Region(outer) - inner);
                    } else {
                        KWin::effects->addRepaint(outer);
                    }
                } else if (it->hasFramelessShadow && KWin::effects) {
                    KWin::effects->addRepaint(framelessShadowLogicalRect(w));
                } else {
                    w->addRepaintFull();
                }
            }
        }

        if (it->redirected && it->hasFramelessShadow && !radiiAllZero(it->currentRadiiDip)) {
            const KWin::RectF shadowRect = framelessShadowLogicalRect(w);
            it->lastShadowRepaintRect = shadowRect;
            if (w->opacity() < 0.999 || it->lastPaintedOpacity < 0.999f) {
                data.paint += KWin::Region(shadowRect.toAlignedRect());
            } else {
                const double maxR = double(std::max({it->currentRadiiDip.x(),
                                                     it->currentRadiiDip.y(),
                                                     it->currentRadiiDip.z(),
                                                     it->currentRadiiDip.w()}));
                expandShadowRingDamage(w->frameGeometry(), shadowRect, maxR);
            }
        }
    }

    for (auto pit = m_popups.begin(); pit != m_popups.end(); ++pit) {
        KWin::EffectWindow *w = pit.key();
        if (!w || !w->isVisible()) {
            continue;
        }
        if (pit->supersededByNewMenu) {
            if (pit->lastPaintedOpacity > 0.0f) {
                const KWin::RectF wipeRect = pit->hasAnalyticalShadow
                    ? framelessShadowLogicalRect(w)
                    : w->frameGeometry();
                data.paint += KWin::Region(wipeRect.toAlignedRect());
                pit->lastPaintedOpacity = 0.0f;
            }
            continue;
        }
        if (!pit->hasAnalyticalShadow) {
            continue;
        }
        const KWin::RectF shadowRect = framelessShadowLogicalRect(w);
        pit->lastShadowRepaintRect = shadowRect;
        if (w->isDeleted() || w->opacity() < 0.999 || pit->lastPaintedOpacity < 0.999f) {
            data.paint += KWin::Region(shadowRect.toAlignedRect());
        } else {
            expandShadowRingDamage(w->frameGeometry(), shadowRect, double(pit->radiusDip));
        }
    }

    for (auto sit = m_slidePopups.begin(); sit != m_slidePopups.end(); ++sit) {
        KWin::EffectWindow *w = sit.key();
        if (!w || !w->isVisible()) {
            continue;
        }
        // On the first live paint, or after a resize/reposition, request a
        // complete card sample even if only a small part of the popup was
        // damaged. This extends an existing frame; it does not start a timer
        // or continuously schedule repaints while the flyout is idle.
        if (!w->isDeleted() && !w->isX11Client() && m_transparencyEnabled
            && m_blurEnabled && isShellFlyoutPopup(w) && w->surface()
            && !w->surface()->blurRegion().isEmpty()) {
            const auto snapshot = m_flyoutBackdrops.value(w);
            const auto cards = m_popupCardsCache.constFind(w);
            if (!snapshot || snapshot->frame != w->frameGeometry()
                || (cards != m_popupCardsCache.constEnd() && snapshot->cards != *cards)) {
                data.paint += KWin::Region(w->frameGeometry().toAlignedRect());
            }
        }
        if (sit->lastSlideRepaintRect.isEmpty()) {
            continue;
        }
        if (sit->supersededByNewPopup || sit->slideCompleted) {
            data.paint += KWin::Region(sit->lastSlideRepaintRect.toAlignedRect());
            sit->lastSlideRepaintRect = KWin::RectF();
        } else {
            data.paint += KWin::Region(sit->lastSlideRepaintRect.toAlignedRect());
        }
    }

    m_hasTick = anyAnimating;
    KWin::OffscreenEffect::prePaintScreen(data);
}

void WindowsModernCornersEffect::postPaintScreen()
{
    KWin::OffscreenEffect::postPaintScreen();
    if (!KWin::effects) {
        return;
    }
    for (auto it = m_windows.constBegin(); it != m_windows.constEnd(); ++it) {
        KWin::EffectWindow *w = it.key();
        if (!w || !w->isVisible() || !it->redirected || !it->hasFramelessShadow
            || radiiAllZero(it->currentRadiiDip)) {
            continue;
        }
        if (w->isDeleted() || w->opacity() < 0.999 || it->lastPaintedOpacity < 0.999f) {
            KWin::effects->addRepaint(framelessShadowLogicalRect(w));
        }
    }
    for (auto pit = m_popups.constBegin(); pit != m_popups.constEnd(); ++pit) {
        KWin::EffectWindow *w = pit.key();
        if (!w || !w->isVisible() || !pit->hasAnalyticalShadow || pit->supersededByNewMenu) {
            continue;
        }
        if (w->isDeleted() && pit->lastPaintedOpacity <= 0.0f) {
            continue;
        }
        if (w->isDeleted() || w->opacity() < 0.999 || pit->lastPaintedOpacity < 0.999f) {
            KWin::effects->addRepaint(framelessShadowLogicalRect(w));
        }
    }
    for (auto sit = m_slidePopups.constBegin(); sit != m_slidePopups.constEnd(); ++sit) {
        KWin::EffectWindow *w = sit.key();
        if (!w || !w->isVisible() || sit->lastSlideRepaintRect.isEmpty()
            || sit->supersededByNewPopup || sit->slideCompleted) {
            continue;
        }
        KWin::effects->addRepaint(sit->lastSlideRepaintRect);
    }
}

void WindowsModernCornersEffect::prePaintWindow(KWin::RenderView *view,
                                                KWin::EffectWindow *w,
                                                KWin::WindowPrePaintData &data)
{
    // KWin 6.8 WorkspaceScene::paintSimpleScreen intersects Phase2Data::region (deviceRegion)
    // with windowItem->boundingRect() whenever !(mask & PAINT_WINDOW_TRANSFORMED). For shadowless
    // menus/tooltips/frameless windows whose WindowItem lacks a ShadowItem, boundingRect() equals
    // frameGeometry(), which would scissor drawFramelessShadow right at frameGeometry() and leave
    // four dark corner triangles inside the 8 DIP corner arc. Marking PAINT_WINDOW_TRANSFORMED
    // preserves the expanded shadow-ring damage (while WindowForceBlurRole keeps BlurEffect active).
    auto it = m_windows.constFind(w);
    if (it != m_windows.constEnd() && it->redirected && !radiiAllZero(it->currentRadiiDip)) {
        data.setTranslucent();
        if (it->hasFramelessShadow) {
            data.setTransformed();
        }
    } else {
        auto pit = m_popups.constFind(w);
        if (pit != m_popups.constEnd()) {
            data.setTranslucent();
            if (pit->hasAnalyticalShadow || w->isDeleted()
                || w->opacity() < 0.999 || pit->lastPaintedOpacity < 0.999f) {
                data.setTransformed();
            }
        } else if (w && (m_slidePopups.contains(w) || isShellFlyoutPopup(w))) {
            // Never setTransformed() unconditionally on live stationary shell flyouts: doing so
            // forces KWin's WorkspaceScene into PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS for the
            // entire screen while Start/Search/Quick Settings is open. SlidingPopupsEffect (chain 40)
            // already sets PAINT_WINDOW_TRANSFORMED during active slide-in/out; we only need to set
            // it ourselves once w->isDeleted() (closing flyout fallback) or w->opacity() < 0.999.
            data.setTranslucent();
            if (w->isDeleted() || w->opacity() < 0.999) {
                data.setTransformed();
            }
        } else if (w && w->isDeleted() && (w->isAppletPopup() || w->isPopupWindow())) {
            data.setTranslucent();
            data.setTransformed();
        }
    }
    KWin::effects->prePaintWindow(view, w, data);
}

template <typename ResultT, typename Fn>
inline ResultT dispatchEffectResult(Fn &&fn)
{
    if constexpr (std::is_void_v<ResultT>) {
        (void)fn();
    } else {
        return fn();
    }
}

template <typename BaseFn>
inline bool callBaseBoolOrVoid(BaseFn &&fn)
{
    if constexpr (std::is_void_v<std::invoke_result_t<BaseFn>>) {
        fn();
        return true;
    } else {
        return fn();
    }
}

WindowsModernCornersEffect::EffectPaintResult WindowsModernCornersEffect::paintWindow(
    const KWin::RenderTarget &renderTarget,
    const KWin::RenderViewport &viewport,
    KWin::EffectWindow *w,
    int mask,
    const KWin::Region &deviceRegion,
    KWin::WindowPaintData &data)
{
    return dispatchEffectResult<EffectPaintResult>([&] {
        return paintWindowImpl(renderTarget, viewport, w, mask, deviceRegion, data);
    });
}

bool WindowsModernCornersEffect::paintWindowImpl(
    const KWin::RenderTarget &renderTarget,
    const KWin::RenderViewport &viewport,
    KWin::EffectWindow *w,
    int mask,
    const KWin::Region &deviceRegion,
    KWin::WindowPaintData &data)
{
    KWin::Region effectiveDeviceRegion = deviceRegion;
    if (w && (!KWin::effects || !KWin::effects->hasActiveFullScreenEffect())) {
        if (!w->isDeleted() && !w->hasDecoration() && !w->isDock() && !w->isDesktop()) {
            syncSlidePopupState(w);
        }
        auto sit = m_slidePopups.find(w);
        if (sit != m_slidePopups.end()) {
            if (sit->supersededByNewPopup || sit->slideCompleted) {
                data.setOpacity(0.0);
                return true;
            }
            const double dx = data.xTranslation();
            const double dy = data.yTranslation();
            const double op = data.opacity();
            const bool hasSlideTranslation = std::abs(dx) > 0.001 || std::abs(dy) > 0.001;
            if ((mask & PAINT_WINDOW_TRANSFORMED) != 0
                && (hasSlideTranslation || op < 0.999999)) {
                const KWin::RectF eg = w->expandedGeometry();
                const KWin::RectF screenGeo = KWin::effects
                    ? KWin::effects->clientArea(KWin::FullScreenArea, w)
                    : viewport.renderRect();
                const double offset = std::max(0, sit->offset);

                double origSpan = 0.0;
                double fullTravel = 0.0;
                double signX = 0.0;
                double signY = 0.0;
                KWin::RectF panelClipLogical = screenGeo;
                switch (static_cast<KWin::SlideInterface::Location>(sit->location)) {
                case KWin::SlideInterface::Left:
                    origSpan = eg.width();
                    fullTravel = std::max(eg.width(), eg.right() - (screenGeo.left() + offset));
                    signX = -1.0;
                    panelClipLogical.setLeft(screenGeo.left() + offset);
                    break;
                case KWin::SlideInterface::Top:
                    origSpan = eg.height();
                    fullTravel = std::max(eg.height(), eg.bottom() - (screenGeo.top() + offset));
                    signY = -1.0;
                    panelClipLogical.setTop(screenGeo.top() + offset);
                    break;
                case KWin::SlideInterface::Right:
                    origSpan = eg.width();
                    fullTravel = std::max(eg.width(), (screenGeo.right() - offset) - eg.left());
                    signX = 1.0;
                    panelClipLogical.setRight(screenGeo.right() - offset);
                    break;
                case KWin::SlideInterface::Bottom:
                default:
                    origSpan = eg.height();
                    fullTravel = std::max(eg.height(), (screenGeo.bottom() - offset) - eg.top());
                    signY = 1.0;
                    panelClipLogical.setBottom(screenGeo.bottom() - offset);
                    break;
                }

                if (fullTravel > 1.0 && origSpan > 1.0) {
                    // KWin 6.8's builtin SlidingPopupsEffect (chain position 40, before us at 75)
                    // caps slide travel at fontHeight * 8 (~144 DIP) and multiplies data.opacity()
                    // by timeline.value() whenever expandedGeometry exceeds that cap, turning Start,
                    // Search, Quick Settings, and Notification Center transparent on open and close.
                    // And whenever scripted fadingpopups (chain 60: 150 ms Linear open, 600 ms OutQuart
                    // close, dx == dy == 0) grabs the window instead, it fades data.opacity() without
                    // sliding or clipping at the panel edge. In ALL cases, enforce 100% Acrylic opacity
                    // (data.setOpacity(1.0)), slide across fullTravel on 26H2 OpenKeySpline / CloseKeySpline,
                    // and scissor at panelClipLogical so flyouts emerge cleanly from behind the taskbar.
                    double oneMinusT = 0.0;
                    if (!hasSlideTranslation && w->isDeleted() && op < 0.999999) {
                        const double p600 = std::clamp(
                            1.0 - std::sqrt(std::sqrt(std::clamp(op, 0.0, 1.0))), 0.0, 1.0);
                        const double p = std::clamp(p600 / (167.0 / 600.0), 0.0, 1.0);
                        if (p >= 0.995) {
                            sit->slideCompleted = true;
                            data.setOpacity(0.0);
                            return true;
                        }
                        const double u = 1.0 - std::cbrt(std::max(0.0, 1.0 - p));
                        oneMinusT = std::clamp(3.0 * u * u - 2.0 * u * u * u, 0.0, 1.0);
                        data.setOpacity(1.0);
                    } else if (!hasSlideTranslation && !w->isDeleted() && op < 0.999999) {
                        const double p = std::clamp(op, 0.0, 1.0);
                        if (p <= 0.001) {
                            data.setOpacity(0.0);
                            return true;
                        }
                        const double u = std::cbrt(p);
                        const double y = 3.0 * u * u - 2.0 * u * u * u;
                        oneMinusT = std::clamp(1.0 - y, 0.0, 1.0);
                        data.setOpacity(1.0);
                    } else {
                        if (op < 0.999999) {
                            const double t = std::clamp(op, 0.0, 1.0);
                            if (t <= 0.001) {
                                if (w->isDeleted()) {
                                    sit->slideCompleted = true;
                                }
                                data.setOpacity(0.0);
                                return true;
                            }
                            oneMinusT = 1.0 - t;
                            data.setOpacity(1.0);
                        } else {
                            const double curShift = std::hypot(dx, dy);
                            oneMinusT = std::clamp(curShift / origSpan, 0.0, 1.0);
                            if (oneMinusT >= 0.999) {
                                if (w->isDeleted()) {
                                    sit->slideCompleted = true;
                                }
                                data.setOpacity(0.0);
                                return true;
                            }
                        }
                        // Invert KWin SlidingPopupsEffect's OutCubic (open: (1-p)^3) / InCubic (close: p^3)
                        // back to linear normalized progress p in [0, 1], then evaluate exact 26H2 splines:
                        // - OpenKeySpline  = cubic-bezier(0, 0, 0, 1) -> x = u^3,       y = 3u^2 - 2u^3
                        // - CloseKeySpline = cubic-bezier(1, 0, 1, 1) -> x = 1-(1-u)^3, y = 3u^2 - 2u^3
                        if (w->isDeleted()) {
                            const double p = std::clamp(std::cbrt(std::clamp(oneMinusT, 0.0, 1.0)), 0.0, 1.0);
                            const double u = 1.0 - std::cbrt(std::max(0.0, 1.0 - p));
                            oneMinusT = std::clamp(3.0 * u * u - 2.0 * u * u * u, 0.0, 1.0);
                            if (oneMinusT >= 0.999) {
                                sit->slideCompleted = true;
                                data.setOpacity(0.0);
                                return true;
                            }
                        } else {
                            const double p = std::clamp(1.0 - std::cbrt(std::clamp(oneMinusT, 0.0, 1.0)), 0.0, 1.0);
                            const double u = std::cbrt(p);
                            const double y = 3.0 * u * u - 2.0 * u * u * u;
                            oneMinusT = std::clamp(1.0 - y, 0.0, 1.0);
                        }
                    }
                    const double scale = std::max(1.0, viewport.scale());
                    const double desiredDx = std::round(signX * fullTravel * oneMinusT * scale) / scale;
                    const double desiredDy = std::round(signY * fullTravel * oneMinusT * scale) / scale;
                    const KWin::RectF prevSlideRect = sit->lastSlideRepaintRect;
                    const KWin::RectF curSlideRect = eg.translated(desiredDx, desiredDy).adjusted(-2.0, -2.0, 2.0, 2.0);
                    sit->lastSlideRepaintRect = prevSlideRect.isEmpty() ? curSlideRect : (prevSlideRect | curSlideRect);
                    if (KWin::effects && !prevSlideRect.isEmpty() && prevSlideRect != curSlideRect) {
                        KWin::effects->addRepaint(prevSlideRect);
                    }
                    if (!hasSlideTranslation && !panelClipLogical.isEmpty()) {
                        const KWin::Region panelDeviceClip =
                            viewport.mapToDeviceCoordinatesAligned(panelClipLogical.toAlignedRect());
                        effectiveDeviceRegion = (effectiveDeviceRegion == KWin::Region::infinite())
                            ? panelDeviceClip
                            : (effectiveDeviceRegion & panelDeviceClip);
                        if (effectiveDeviceRegion.isEmpty()) {
                            return true;
                        }
                    }
                    data.translate(desiredDx - dx, desiredDy - dy);
                }
            } else {
                if (!w->isDeleted() && op < 0.999999) {
                    // If fadingpopups (chain 60) grabbed open without PAINT_WINDOW_TRANSFORMED,
                    // still lock opacity to 1.0 so the flyout never fades in from pale translucent.
                    data.setOpacity(1.0);
                }
                if (!w->isDeleted() && !sit->lastSlideRepaintRect.isEmpty()) {
                    if (KWin::effects) {
                        KWin::effects->addRepaint(sit->lastSlideRepaintRect);
                    }
                    sit->lastSlideRepaintRect = KWin::RectF();
                }
            }
        } else {
            // Non-sliding transient menus, Jump Lists, dropdowns, tooltips, and floating popups:
            // KWin's scripted fadingpopups animates fade-in as 150 ms Linear and fade-out as a
            // sluggish 600 ms OutQuart ghost (op = (1 - p)^4). Remap open to 26H2 OpenKeySpline
            // cubic-bezier(0, 0, 0, 1) with a crisp 6 DIP directional reveal on menus, and
            // compress close fade-out to 83 ms (ControlFasterAnimationDuration) without touching
            // WindowClosedGrabRole (preserving KWin's EffectWindowDeletedRef lifetime safety).
            const auto pit = m_popups.constFind(w);
            const double op = data.opacity();
            const bool managedPopup = (pit != m_popups.constEnd() && !pit->supersededByNewMenu);
            const bool closingUnmappedPopup = !managedPopup && w->isDeleted()
                && (w->isAppletPopup() || w->isPopupWindow())
                && !w->isNotification() && !w->isCriticalNotification() && !isPlasmaOsd(w);
            if ((managedPopup || closingUnmappedPopup) && !isInputMethodPopup(w) && op < 0.999) {
                if (w->isDeleted()) {
                    const double p = std::clamp(
                        1.0 - std::sqrt(std::sqrt(std::clamp(op, 0.0, 1.0))), 0.0, 1.0);
                    const double closeT = std::clamp(p / (83.0 / 600.0), 0.0, 1.0);
                    if (closeT >= 0.995) {
                        if (managedPopup) {
                            auto mpit = m_popups.find(w);
                            if (mpit != m_popups.end()) {
                                mpit->lastPaintedOpacity = 0.0f;
                            }
                        }
                        data.setOpacity(0.0);
                        return true;
                    }
                    data.setOpacity(1.0 - closeT);
                } else if (managedPopup && op > 0.001) {
                    const double u = std::cbrt(std::clamp(op, 0.0, 1.0));
                    const double y = std::clamp(3.0 * u * u - 2.0 * u * u * u, 0.0, 1.0);
                    if (w->isTooltip()) {
                        data.setOpacity(y);
                    } else {
                        data.setOpacity(std::clamp(y * 1.35, 0.0, 1.0));
                        const KWin::RectF screenGeo = KWin::effects
                            ? KWin::effects->clientArea(KWin::FullScreenArea, w)
                            : viewport.renderRect();
                        const double dirY = (w->frameGeometry().bottom() >= screenGeo.bottom() - 72.0)
                            ? 1.0
                            : -1.0;
                        data.translate(0.0, dirY * 6.0 * (1.0 - y));
                    }
                }
            }
        }
    }
    return callBaseBoolOrVoid([&] {
        return KWin::OffscreenEffect::paintWindow(renderTarget, viewport, w, mask, effectiveDeviceRegion, data);
    });
}

std::vector<KWin::RectF> WindowsModernCornersEffect::extractAcrylicCardsLocal(
    const KWin::EffectWindow *w,
    int mask,
    bool *usedCachedCards) const
{
    Q_UNUSED(mask);
    if (usedCachedCards) {
        *usedCachedCards = false;
    }
    std::vector<KWin::RectF> cards;
    if (!w) {
        return cards;
    }

    const KWin::RectF fg = w->frameGeometry();
    const KWin::RectF localBounds(0.0, 0.0, fg.width(), fg.height());
    if (localBounds.isEmpty()) {
        return cards;
    }

    // While live, KWin's BlurEffect pre-blurs the committed blur region.
    // Wayland releases that region before windowClosed. Preserve its exact
    // card geometry until windowDeleted so the closing Acrylic pass can
    // reuse the saved live backdrop, or the existing fallback if unavailable.
    if (!w->isDeleted()) {
        if (const KWin::SurfaceInterface *surf = w->surface()) {
            const KWin::RegionF blurReg = surf->blurRegion();
            if (!blurReg.isEmpty()) {
                cards = mergeBlurClusters(blurReg, w->bufferGeometry().topLeft() - fg.topLeft());

                if (!w->isDock()) {
                    const KWin::RectF borderSafeBounds =
                        (localBounds.width() > 2.0 && localBounds.height() > 2.0)
                        ? localBounds.adjusted(0.5, 0.5, -0.5, -0.5)
                        : localBounds;
                    for (KWin::RectF &card : cards) {
                        // Meet the midline of the 1px outer border (0.5 DIP inset) so the SDF
                        // rounded AcrylicLuminosity box leaves zero inner gap and zero outer fringe.
                        card = card.adjusted(-0.5, -0.5, 0.5, 0.5).intersected(borderSafeBounds);
                    }
                    if (!cards.empty()) {
                        m_popupCardsCache[w] = cards;
                    }
                } else {
                    for (KWin::RectF &card : cards) {
                        card = card.intersected(localBounds);
                    }
                }
                return cards;
            }
        }
    }

    // When a Wayland popup closes (w->isDeleted(), w->surface() == nullptr) or transitions
    // before its next Wayland blur-region commit, preserve its last verified card geometry so
    // KWin's slide/fade animations never drop Acrylic and expose unblurred transparency.
    if (!w->isDock()) {
        const auto cachedIt = m_popupCardsCache.constFind(w);
        if (cachedIt != m_popupCardsCache.constEnd() && !cachedIt->empty()) {
            const KWin::RectF borderSafeBounds =
                (localBounds.width() > 2.0 && localBounds.height() > 2.0)
                ? localBounds.adjusted(0.5, 0.5, -0.5, -0.5)
                : localBounds;
            for (const KWin::RectF &c : *cachedIt) {
                const KWin::RectF clipped = c.intersected(borderSafeBounds);
                if (!clipped.isEmpty()) {
                    cards.push_back(clipped);
                }
            }
            if (!cards.empty()) {
                if (usedCachedCards) {
                    // Both closing popups/flyouts (w->isDeleted(), already erased from
                    // BlurEffect::m_windows on Wayland surfaceDestroyed) and live pre-commit /
                    // mid-unmap surfaces with an empty blurRegion require the pyramid blur pass.
                    *usedCachedCards = true;
                }
                return cards;
            }
        }
    }

    // Fallback for XWayland menus/tooltips (where the blur hint lives on X11 atoms),
    // Frame-0 managed Wayland QMenu/PlasmaExtras.Menu popups during Kvantum BlurHelper's
    // 10 ms QBasicTimer pre-commit window, and closing shell flyouts without cached cards.
    const bool managedWaylandPopup = !w->isX11Client()
        && m_popups.contains(const_cast<KWin::EffectWindow *>(w));
    const bool closingShellFlyoutFallback = !w->isX11Client() && w->isDeleted()
        && (isShellFlyoutPopup(w) || m_slidePopups.contains(const_cast<KWin::EffectWindow *>(w)));
    if ((w->isX11Client() && isFramelessMenuOrTipPopup(w)) || managedWaylandPopup || closingShellFlyoutFallback) {
        const KWin::RectF insetBounds =
            (localBounds.width() > 2.0 && localBounds.height() > 2.0)
            ? localBounds.adjusted(0.5, 0.5, -0.5, -0.5)
            : localBounds;
        cards.push_back(insetBounds);
        if ((managedWaylandPopup || closingShellFlyoutFallback || w->isDeleted()) && usedCachedCards) {
            *usedCachedCards = true;
        }
    }

    return cards;
}

void WindowsModernCornersEffect::renderAcrylicBackdrop(
    const KWin::RenderTarget &renderTarget,
    const KWin::RenderViewport &viewport,
    KWin::EffectWindow *w,
    int mask,
    const KWin::Region &deviceRegion,
    const KWin::WindowPaintData &data)
{
    // A deleted Wayland popup may lose its live type/blur hints before the
    // compositor finishes painting it. A previously verified flyout sample
    // remains eligible until windowDeleted, respecting global transparency.
    const auto snapshot = w ? m_flyoutBackdrops.value(w) : nullptr;
    const bool retainedFlyout = w && w->isDeleted() && snapshot
        && m_transparencyEnabled && m_blurEnabled;
    if (!shouldApplyAcrylicPass(w) && !retainedFlyout) {
        return;
    }

    const float winOpacity = float(w->opacity() * data.opacity());
    if (winOpacity <= 0.02f) {
        return;
    }

    bool usedCachedCards = false;
    const std::vector<KWin::RectF> cardsLocal = extractAcrylicCardsLocal(w, mask, &usedCachedCards);
    if (cardsLocal.empty()) {
        return;
    }

    const double scale = viewport.scale();
    const KWin::RectF fg = w->frameGeometry();
    const QPointF animOffset(data.xTranslation(), data.yTranslation());

    KWin::RectF unionGlobal;
    for (const KWin::RectF &c : cardsLocal) {
        const KWin::RectF cg = c.translated(fg.topLeft() + animOffset);
        unionGlobal = unionGlobal.isEmpty() ? cg : (unionGlobal | cg);
    }

    const KWin::Rect viewportLogical = viewport.renderRect().toAlignedRect();
    const KWin::Rect cardUnionLogical = unionGlobal.toAlignedRect().intersected(viewportLogical);
    if (cardUnionLogical.isEmpty()) {
        return;
    }

    // Clip strictly to the per-window deviceRegion passed by KWin's ItemRendererOpenGL / SlidingPopupsEffect
    // (already in unrotated device coordinates, matching KWin::OffscreenData::paint). Never clip to the
    // whole-screen damage region, which would overpaint unrepainted QMenu rows or protrude below sliding popups.
    const bool clip = (deviceRegion != KWin::Region::infinite());
    if (clip) {
        const KWin::Region blitDevice = viewport.mapToDeviceCoordinatesAligned(cardUnionLogical);
        if (!deviceRegion.intersects(blitDevice)) {
            return;
        }
    }
    const KWin::Region scissorRegion = clip
        ? viewport.transform().map(deviceRegion, renderTarget.transformedSize())
        : KWin::Region();
    if (clip && scissorRegion.isEmpty()) {
        return;
    }

    // On the Dock taskbar:
    // 1. Normal desktop compositing (!screenTransformed): sample the live KWin BlurEffect-blurred
    //    renderTarget so windows above/behind the bar and desktop wallpaper diffuse smoothly across
    //    the full width just like Windows 11 26H2 DWM DesktopAcrylicController (zero isolated center
    //    island and zero dark/light double-tinting via u_acrylicBaseVeil compensation).
    // 2. Screen-transformed states (Overview / WindowView / DesktopGrid when BlurEffect suspends):
    //    seamlessly sample wide-blurred m_taskbarWallpaperTex (kTaskbarBlurRadius = 20).
    const bool screenTransformed = (mask & (PAINT_SCREEN_TRANSFORMED | PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS)) != 0;
    const bool useTaskbarWallpaper = w->isDock()
        && m_taskbarWallpaperTex && !m_taskbarWallpaperTex->isNull()
        && screenTransformed;
    const bool isMenuOrTip = !w->isDock() && isFramelessMenuOrTipPopup(w);
    const bool isOsd = !w->isDock() && isPlasmaOsd(w);
    const bool useFrozenBackdrop = snapshot && !useTaskbarWallpaper
        && (w->isDeleted() || usedCachedCards)
        && snapshot->frame == fg && snapshot->viewport == viewport.renderRect()
        && snapshot->cards == cardsLocal && qFuzzyCompare(snapshot->scale, scale)
        && snapshot->colorspace == renderTarget.colorDescription();
    const bool usePyramidBlur = !useFrozenBackdrop && !useTaskbarWallpaper
        && (usedCachedCards || isMenuOrTip || isOsd);
    // The fallback is still needed if a flyout closes before its first
    // complete live paint or when its output/geometry no longer matches.
    static constexpr double kPyramidHaloDip = 96.0;
    const KWin::Rect blitLogical = useFrozenBackdrop ? snapshot->bounds
        : usePyramidBlur
        ? unionGlobal.adjusted(-kPyramidHaloDip, -kPyramidHaloDip, kPyramidHaloDip, kPyramidHaloDip)
              .toAlignedRect()
              .intersected(viewportLogical)
        : ((!useTaskbarWallpaper && clip)
               ? viewport.mapFromDeviceCoordinatesAligned(deviceRegion.boundingRect())
                     .adjusted(-2, -2, 2, 2)
                     .intersected(cardUnionLogical)
               : cardUnionLogical);
    if (blitLogical.isEmpty()) {
        return;
    }

    KWin::GLTexture *sourceTex = nullptr;
    int dstW = 1;
    int dstH = 1;

    if (useFrozenBackdrop) {
        sourceTex = snapshot->texture.get();
        dstW = sourceTex->width();
        dstH = sourceTex->height();
    } else if (useTaskbarWallpaper) {
        sourceTex = m_taskbarWallpaperTex.get();
    } else if (usePyramidBlur) {
        // Diffuse closing flyouts/popups, frameless menus/tooltips, and Frame-0 pre-commit popups
        // through an alias-free 2x-step pyramid downsample + dual low-frequency smoothing + progressive
        // tent upsample pass (1 -> 1/2 -> 1/4 -> 1/8 -> 1/16 -> 1/32 -> 1/64 <-> 1/32 -> 1/16 -> 1/8)
        // ping-ponging strictly between distinct FBOs (m_backdropFbo and m_blurFallbackFbo). This
        // matches KWin BlurStrength=15 and Windows 11 26H2 DWM GaussianBlur(sigma = 30 DIP) so
        // closing flyouts never turn sharp/transparent during SlidingPopupsEffect retraction.
        const int fullW = std::max(1, int(std::round(double(blitLogical.width()) * scale)));
        const int fullH = std::max(1, int(std::round(double(blitLogical.height()) * scale)));
        const int w2 = std::clamp((fullW + 1) / 2, 2, 2048);
        const int h2 = std::clamp((fullH + 1) / 2, 2, 2048);
        const int w4 = std::clamp((w2 + 1) / 2, 2, 1024);
        const int h4 = std::clamp((h2 + 1) / 2, 2, 1024);
        const int w8 = std::clamp((w4 + 1) / 2, 2, 512);
        const int h8 = std::clamp((h4 + 1) / 2, 2, 512);
        const int w16 = std::clamp((w8 + 1) / 2, 2, 256);
        const int h16 = std::clamp((h8 + 1) / 2, 2, 256);
        const int w32 = std::clamp((w16 + 1) / 2, 2, 128);
        const int h32 = std::clamp((h16 + 1) / 2, 2, 128);
        const int w64 = std::clamp((w32 + 1) / 2, 2, 64);
        const int h64 = std::clamp((h32 + 1) / 2, 2, 64);
        if (!ensureBackdropScratch(w2, h2) || !ensureBlurFallbackScratch(w4, h4)) {
            return;
        }
        // Pad a 1-texel right/bottom/corner clamp border into dstFbo from the currently bound
        // read FBO (distinct FBOs, GLES-safe) before any GL_LINEAR upsample from dstFbo so
        // oversold scratch textures never bleed stale texels at (dstSubW, dstSubH).
        const auto padClampBorder = [](KWin::GLFramebuffer *dstFbo,
                                       int srcSubW, int srcSubH,
                                       int dstSubW, int dstSubH) {
            const QSize dstSize = dstFbo->size();
            if (dstSubW < dstSize.width()) {
                dstFbo->blitFromFramebuffer(
                    KWin::Rect(srcSubW - 1, 0, 1, srcSubH),
                    KWin::Rect(dstSubW, 0, 1, dstSubH),
                    GL_LINEAR);
            }
            if (dstSubH < dstSize.height()) {
                dstFbo->blitFromFramebuffer(
                    KWin::Rect(0, srcSubH - 1, srcSubW, 1),
                    KWin::Rect(0, dstSubH, dstSubW, 1),
                    GL_LINEAR);
            }
            if (dstSubW < dstSize.width() && dstSubH < dstSize.height()) {
                dstFbo->blitFromFramebuffer(
                    KWin::Rect(srcSubW - 1, srcSubH - 1, 1, 1),
                    KWin::Rect(dstSubW, dstSubH, 1, 1),
                    GL_NEAREST);
            }
        };
        const GLboolean scissorBeforeBlit = glIsEnabled(GL_SCISSOR_TEST);
        if (scissorBeforeBlit) {
            glDisable(GL_SCISSOR_TEST);
        }
        const bool blitOk = m_backdropFbo->blitFromRenderTarget(
            renderTarget, viewport, blitLogical, KWin::Rect(0, 0, w2, h2));
        if (blitOk) {
            const auto stepBlit = [&padClampBorder](KWin::GLFramebuffer *src, KWin::GLFramebuffer *dst,
                                                    int sw, int sh, int dw, int dh, bool pad) {
                KWin::GLFramebuffer::pushFramebuffer(src);
                dst->blitFromFramebuffer(KWin::Rect(0, 0, sw, sh), KWin::Rect(0, 0, dw, dh), GL_LINEAR);
                if (pad) {
                    padClampBorder(dst, sw, sh, dw, dh);
                }
                KWin::GLFramebuffer::popFramebuffer();
            };
            auto *fboA = m_backdropFbo.get();
            auto *fboB = m_blurFallbackFbo.get();
            // Downsample 1/2 -> 1/64, three C^2 smoothing cycles at 1/64 <-> 1/32, upsample -> 1/8.
            stepBlit(fboA, fboB, w2, h2, w4, h4, false);
            stepBlit(fboB, fboA, w4, h4, w8, h8, false);
            stepBlit(fboA, fboB, w8, h8, w16, h16, false);
            stepBlit(fboB, fboA, w16, h16, w32, h32, false);
            stepBlit(fboA, fboB, w32, h32, w64, h64, true);
            stepBlit(fboB, fboA, w64, h64, w32, h32, false);
            stepBlit(fboA, fboB, w32, h32, w64, h64, true);
            stepBlit(fboB, fboA, w64, h64, w32, h32, false);
            stepBlit(fboA, fboB, w32, h32, w64, h64, true);
            stepBlit(fboB, fboA, w64, h64, w32, h32, true);
            stepBlit(fboA, fboB, w32, h32, w16, h16, true);
            stepBlit(fboB, fboA, w16, h16, w8, h8, true);
        }
        if (scissorBeforeBlit) {
            glEnable(GL_SCISSOR_TEST);
        }
        if (!blitOk) {
            return;
        }
        dstW = w8;
        dstH = h8;
        sourceTex = m_backdropTex.get();
    } else {
        dstW = std::max(1, int(std::round(double(blitLogical.width()) * scale)));
        dstH = std::max(1, int(std::round(double(blitLogical.height()) * scale)));
        if (!ensureBackdropScratch(dstW, dstH)) {
            return;
        }
        // KWin::GLFramebuffer::blitFromFramebuffer invokes glBlitFramebuffer without disabling
        // GL_SCISSOR_TEST; on partial-damage repaints KWin's screen-space glScissor would clip
        // destination Rect(0, 0, dstW, dstH) in m_backdropFbo and leave stale pixels behind.
        const GLboolean scissorBeforeBlit = glIsEnabled(GL_SCISSOR_TEST);
        if (scissorBeforeBlit) {
            glDisable(GL_SCISSOR_TEST);
        }
        const bool blitOk = m_backdropFbo->blitFromRenderTarget(
            renderTarget, viewport, blitLogical, KWin::Rect(0, 0, dstW, dstH));
        if (scissorBeforeBlit) {
            glEnable(GL_SCISSOR_TEST);
        }
        if (!blitOk) {
            return;
        }
        sourceTex = m_backdropTex.get();
    }

    // Save the actual live native-blurred pixels before drawing the Acrylic
    // veil. Never capture a partial/stale damage rectangle, the flyout's own
    // pixels, a sliding frame, or the output of the fallback blur. Reuse the
    // allocation on later complete repaints; windowDeleted frees it.
    const bool stationary = std::abs(animOffset.x()) < 0.001
        && std::abs(animOffset.y()) < 0.001
        && std::abs(data.xScale() - 1.0) < 0.001
        && std::abs(data.yScale() - 1.0) < 0.001;
    if (!useFrozenBackdrop && !usePyramidBlur && !useTaskbarWallpaper
        && !usedCachedCards && !w->isDeleted() && !w->isX11Client()
        && isShellFlyoutPopup(w) && stationary && winOpacity >= 0.999f
        && blitLogical == cardUnionLogical
        && (!clip || deviceRegion.contains(viewport.mapToDeviceCoordinatesAligned(cardUnionLogical)))) {
        auto capture = snapshot;
        const QSize size(dstW, dstH);
        if (!capture || capture->texture->size() != size
            || capture->texture->internalFormat() != sourceTex->internalFormat()) {
            capture.reset();
            auto texture = KWin::GLTexture::allocate(sourceTex->internalFormat(), size, 1);
            if (texture && !texture->isNull()) {
                texture->setFilter(GL_LINEAR);
                texture->setWrapMode(GL_CLAMP_TO_EDGE);
                auto fbo = std::make_unique<KWin::GLFramebuffer>(texture.get());
                if (fbo->valid()) {
                    capture = std::make_shared<AcrylicBackdropSnapshot>();
                    capture->texture = std::move(texture);
                    capture->fbo = std::move(fbo);
                }
            }
        }
        if (capture) {
            const GLboolean scissorBeforeCopy = glIsEnabled(GL_SCISSOR_TEST);
            if (scissorBeforeCopy) {
                glDisable(GL_SCISSOR_TEST);
            }
            const KWin::Rect copyRect(0, 0, dstW, dstH);
            KWin::GLFramebuffer::pushFramebuffer(m_backdropFbo.get());
            capture->fbo->blitFromFramebuffer(copyRect, copyRect, GL_NEAREST);
            KWin::GLFramebuffer::popFramebuffer();
            if (scissorBeforeCopy) {
                glEnable(GL_SCISSOR_TEST);
            }
            capture->frame = fg;
            capture->viewport = viewport.renderRect();
            capture->bounds = blitLogical;
            capture->cards = cardsLocal;
            capture->colorspace = renderTarget.colorDescription();
            capture->scale = scale;
            m_flyoutBackdrops.insert(w, capture);
        }
    }

    // Exact Windows 11 26H2 Build 26300.9974 Direct2D perceptual-sRGB LuminosityBlend + scRGB Tint + Grain:
    // - Taskbar: TaskbarResources.xbf AcrylicBackgroundFillColorBaseBrush / AccentAcrylicInAppFillColorBaseBrush
    // - Menus / Tooltips: 21h1_themeresources.xbf #2C2C2C / #FCFCFC
    // - Flyouts / Toasts: #202020 / #F3F3F3
    AcrylicPassUniforms au;
    au.backdropTexture = sourceTex;
    au.backdropIsSrgb = useTaskbarWallpaper;
    au.opacity = winOpacity;

    QMatrix4x4 mvp = viewport.projectionMatrix();
    mvp.translate(float(std::round(w->x() * scale)), float(std::round(w->y() * scale)));
    mvp *= data.toMatrix(scale);
    au.mvp = mvp;

    float radiusDip = kNormalCornerRadiusDip;
    if (w->isDock()) {
        const KWin::Rect screenGeo = w->screen() ? w->screen()->geometry() : viewport.renderRect().toAlignedRect();
        const bool floatingDock = (fg.width() < double(screenGeo.width()) - 4.0)
            && (fg.height() < double(screenGeo.height()) - 4.0);
        radiusDip = floatingDock ? kNormalCornerRadiusDip : 0.0f;

        // Match panel-frames.py MATERIALS ("#141414" @ 0.55 dark, "#F3F3F3" @ 0.50 light) so
        // kAcrylicLuminosityFragmentShader algebraically un-blends the Dock SVG base veil across
        // the full [0..255] sRGB gamut without lower/upper clamping, while keeping QuickSceneEffect
        // WindowThumbnails (Win+Tab Overview) completely flash-free.
        au.baseVeilColor = m_darkMode ? QColor(0x14, 0x14, 0x14) : QColor(0xF3, 0xF3, 0xF3);
        au.baseVeilOpacity = m_darkMode ? 0.55f : 0.50f;

        // Exact 26H2 TaskbarResources.xbf @0xf412 (AcrylicInAppFillColorBaseBrush) &
        // 21h1_themeresources.xbf @0xeefc / @0xef32 / @0x1738f:
        // - Accent: TintOpacity = 0.80, TintLuminosityOpacity = 0.80
        // - Dark:   TintColor = #202020, TintOpacity = 0.50, TintLuminosityOpacity = 0.96
        // - Light:  TintColor = #F3F3F3, TintOpacity = 0.00, TintLuminosityOpacity = 0.90
        if (m_taskbarUsesAccent && m_taskbarAccentColor.isValid()) {
            au.tintColor = m_taskbarAccentColor;
            au.tintOpacity = 0.80f;
            au.luminosityOpacity = 0.80f;
            au.noiseStrength = 0.020f;
        } else if (m_darkMode) {
            au.tintColor = QColor(0x20, 0x20, 0x20);
            au.tintOpacity = 0.50f;
            au.luminosityOpacity = 0.96f;
            au.noiseStrength = 0.020f;
        } else {
            // Include 26H2 LayerOnAcrylicFillColorDefault (#40FFFFFF = 0.25) chroma calming
            // so KWin's tighter blur kernel never stains Light taskbar chrome saturated blue.
            au.tintColor = QColor(0xF3, 0xF3, 0xF3);
            au.tintOpacity = 0.25f;
            au.luminosityOpacity = 0.90f;
            au.noiseStrength = 0.020f;
        }
    } else {
        if (w->isTooltip()) {
            radiusDip = m_popups.contains(w) ? kKvantumTooltipRadiusDip : kPlasmaTooltipRadiusDip;
        } else {
            radiusDip = kNormalCornerRadiusDip;
        }
        // Match ColorType.cardFill / Win11Palette.acrylicPanel / popup-frames.py ("#141414" @ 0.55
        // dark, "#F3F3F3" @ 0.50 light) and Kvantum / DesktopMenuStyle ("#242424" @ 0.55 dark,
        // "#FFFFFF" @ 0.50 light) so kAcrylicLuminosityFragmentShader algebraically un-blends the
        // client base veil across [0..255]^3 with zero lower/upper clamping and full 0.020 grain.
        const bool hasPlasmaFrameShadow = w->window() && w->window()->shadow() != nullptr;
        if (isPlasmaSvgTooltip(w)) {
            au.baseVeilColor = m_darkMode ? QColor(0x2C, 0x2C, 0x2C) : QColor(0xF9, 0xF9, 0xF9);
            au.baseVeilOpacity = 0.60f;
        } else if (isMenuOrTip && !hasPlasmaFrameShadow) {
            au.baseVeilColor = m_darkMode ? QColor(0x24, 0x24, 0x24) : QColor(0xFF, 0xFF, 0xFF);
            au.baseVeilOpacity = m_darkMode ? 0.55f : 0.50f;
        } else {
            au.baseVeilColor = m_darkMode ? QColor(0x14, 0x14, 0x14) : QColor(0xF3, 0xF3, 0xF3);
            au.baseVeilOpacity = m_darkMode ? 0.55f : 0.50f;
        }
        // Transient top-level menu/tooltip Desktop Acrylic (#2C2C2C / #FCFCFC) and shell flyout
        // BaseBrush + LayerOnAcrylicFillColorDefault (#40FFFFFF = 0.25 in Light mode).
        if (m_darkMode) {
            au.tintColor = isMenuOrTip ? QColor(0x2C, 0x2C, 0x2C) : QColor(0x20, 0x20, 0x20);
            au.tintOpacity = 0.50f;
            au.luminosityOpacity = 0.96f;
            au.noiseStrength = 0.020f;
        } else {
            au.tintColor = isMenuOrTip ? QColor(0xFC, 0xFC, 0xFC) : QColor(0xF3, 0xF3, 0xF3);
            au.tintOpacity = isMenuOrTip ? 0.40f : 0.25f;
            au.luminosityOpacity = 0.90f;
            au.noiseStrength = 0.020f;
        }
    }

    // Algebraic fade compensation for opacity-fading popups/flyouts/menus/tooltips: when the
    // client surface's base veil (alpha = v) also fades by op = winOpacity, setting
    // alpha_a = op * (1 - v) / (1 - v * op) makes [AcrylicPreVeil + FadingSurface] equal
    // op * TargetAcrylic + (1 - op) * Backdrop identically without lightening dark flyouts.
    if (!w->isDock()
        && winOpacity < 0.999f && au.baseVeilOpacity > 0.0f && au.baseVeilOpacity < 0.95f) {
        const float denom = 1.0f - au.baseVeilOpacity * winOpacity;
        au.opacity = (denom > 1e-4f)
            ? std::clamp(winOpacity * (1.0f - au.baseVeilOpacity) / denom, 0.0f, 1.0f)
            : winOpacity;
    }

    const KWin::Rect screenGeo = w->screen() ? w->screen()->geometry() : viewport.renderRect().toAlignedRect();
    const double texW = std::max(1, sourceTex->width());
    const double texH = std::max(1, sourceTex->height());

    if (useTaskbarWallpaper) {
        au.uvClampBounds = QVector4D(0.0f, 0.0f, 1.0f, 1.0f);
    } else {
        // KWin::GLFramebuffer::blitFromFramebuffer places logical destination Rect(0, 0, dstW, dstH)
        // at OpenGL columns [0 .. dstW] and OpenGL rows [texH - dstH .. texH] (top at V_gl = 1.0,
        // bottom at V_gl = (texH - dstH) / texH). Clamp by 0.5 texel so GL_LINEAR never samples outside.
        const float uMin = float(std::min(0.5, 0.5 * double(dstW)) / texW);
        const float uMax = float(std::max(0.5, double(dstW) - 0.5) / texW);
        const float vMin = float((texH - double(dstH) + std::min(0.5, 0.5 * double(dstH))) / texH);
        const float vMax = float((texH - std::min(0.5, 0.5 * double(dstH))) / texH);
        au.uvClampBounds = QVector4D(std::min(uMin, uMax),
                                     std::min(vMin, vMax),
                                     std::max(uMin, uMax),
                                     std::max(vMin, vMax));
    }

    const bool snapSinglePopupCard = m_popups.contains(w) && cardsLocal.size() == 1;
    const KWin::RectF snappedPopupFrame = snapSinglePopupCard
        ? KWin::RectF(KWin::snapToPixels(fg, scale))
        : KWin::RectF();

    for (const KWin::RectF &cardLocal : cardsLocal) {
        QRectF quadScaled(cardLocal.left() * scale,
                          cardLocal.top() * scale,
                          cardLocal.width() * scale,
                          cardLocal.height() * scale);
        if (snapSinglePopupCard) {
            const double snappedW = std::max(1.0, snappedPopupFrame.width() * scale);
            const double snappedH = std::max(1.0, snappedPopupFrame.height() * scale);
            const double insetPx = std::min(0.5 * scale, 0.25 * std::min(snappedW, snappedH));
            quadScaled = QRectF(insetPx,
                                insetPx,
                                std::max(0.0, snappedW - 2.0 * insetPx),
                                std::max(0.0, snappedH - 2.0 * insetPx));
        }
        if (quadScaled.width() < 2.0 || quadScaled.height() < 2.0) {
            continue;
        }

        const float halfW = float(0.5 * quadScaled.width());
        const float halfH = float(0.5 * quadScaled.height());
        // Non-dock cards are inset by 0.5 DIP to meet the midline of the 1px outer border;
        // use concentric corner radius max(0, radiusDip - 0.5) so the 45-degree arc never
        // protrudes outside the 1px border stroke.
        const float effectiveRadiusDip = w->isDock() ? radiusDip : std::max(0.0f, radiusDip - 0.5f);
        const float rPx = std::min(float(effectiveRadiusDip * scale), std::min(halfW, halfH));
        au.boxCenterAndHalfExtentsPx = QVector4D(
            float(quadScaled.left()) + halfW,
            float(quadScaled.top()) + halfH,
            halfW,
            halfH);
        au.cornerRadiusPx = QVector4D(rPx, rPx, rPx, rPx);

        QVector4D uvTopLeftBottomRight(0.0f, 0.0f, 1.0f, 1.0f);
        // Move the saved material with the closing card, rather than reading
        // the changing (and potentially already composited) screen backdrop.
        const KWin::RectF cardGlobal = cardLocal.translated(
            fg.topLeft() + (useFrozenBackdrop ? QPointF() : animOffset));
        if (useTaskbarWallpaper && screenGeo.width() > 0 && screenGeo.height() > 0) {
            // QImage uploaded via GLTexture::upload has top row at V_gl = 0.0, bottom row at V_gl = 1.0.
            uvTopLeftBottomRight = QVector4D(
                float((cardGlobal.left() - double(screenGeo.left())) / double(screenGeo.width())),
                float((cardGlobal.top() - double(screenGeo.top())) / double(screenGeo.height())),
                float((cardGlobal.right() - double(screenGeo.left())) / double(screenGeo.width())),
                float((cardGlobal.bottom() - double(screenGeo.top())) / double(screenGeo.height())));
        } else {
            // Map logical cardGlobal inside blitLogical onto the actual destination sub-rect
            // Rect(0, 0, dstW, dstH) written into sourceTex (1:1 for m_backdropTex, downscaled
            // midW x midH for m_blurFallbackTex) so downscaled closing blur never overflows uvClampBounds.
            const double dstScaleX = double(dstW) / std::max(1.0, double(blitLogical.width()));
            const double dstScaleY = double(dstH) / std::max(1.0, double(blitLogical.height()));
            const double pxLeft = (cardGlobal.left() - double(blitLogical.left())) * dstScaleX;
            const double pxRight = (cardGlobal.right() - double(blitLogical.left())) * dstScaleX;
            const double pxTop = (cardGlobal.top() - double(blitLogical.top())) * dstScaleY;
            const double pxBot = (cardGlobal.bottom() - double(blitLogical.top())) * dstScaleY;
            uvTopLeftBottomRight = QVector4D(
                float(pxLeft / texW),
                float((texH - pxTop) / texH),
                float(pxRight / texW),
                float((texH - pxBot) / texH));
        }

        m_shaders->drawAcrylicRect(
            quadScaled, uvTopLeftBottomRight, au, renderTarget.colorDescription(), scissorRegion, clip);
    }
}

WindowsModernCornersEffect::OffscreenDrawResult WindowsModernCornersEffect::drawWindow(
    const KWin::RenderTarget &renderTarget,
    const KWin::RenderViewport &viewport,
    KWin::EffectWindow *w,
    int mask,
    const KWin::Region &deviceRegion,
    KWin::WindowPaintData &data)
{
    return dispatchEffectResult<OffscreenDrawResult>([&] {
        return drawWindowImpl(renderTarget, viewport, w, mask, deviceRegion, data);
    });
}

bool WindowsModernCornersEffect::drawWindowImpl(
    const KWin::RenderTarget &renderTarget,
    const KWin::RenderViewport &viewport,
    KWin::EffectWindow *w,
    int mask,
    const KWin::Region &deviceRegion,
    KWin::WindowPaintData &data)
{
    if (!m_shaders || !m_shaders->isValid() || !w) {
        return callBaseBoolOrVoid([&] {
            return KWin::OffscreenEffect::drawWindow(renderTarget, viewport, w, mask, deviceRegion, data);
        });
    }

    const double scale = viewport.scale();
    const bool clip = (deviceRegion != KWin::Region::infinite());
    const KWin::Region scissorRegion = clip
        ? viewport.transform().map(deviceRegion, renderTarget.transformedSize())
        : KWin::Region();

    // Path A: Transient popups, menus, tooltips, notifications, and Dock taskbar (not redirected):
    // 1. Render analytical SDF ThemeShadow behind shadowless QMenu / DesktopMenu / QToolTip.
    // 2. Render Direct2D linear-light AcrylicLuminosity + Grain behind blurred surfaces/cards.
    const float effOpacity = float(w->opacity() * data.opacity());
    auto it = m_windows.find(w);
    if (it == m_windows.end() || !it->redirected) {
        const auto sit = m_slidePopups.constFind(w);
        if (sit != m_slidePopups.constEnd() && (sit->supersededByNewPopup || sit->slideCompleted)) {
            return true;
        }
        auto pit = m_popups.find(w);
        if (pit != m_popups.end()) {
            if (pit->supersededByNewMenu) {
                pit->lastPaintedOpacity = 0.0f;
                return true;
            }
            pit->lastPaintedOpacity = effOpacity;
            if (pit->hasAnalyticalShadow) {
                const KWin::RectF snappedFrame = KWin::snapToPixels(w->frameGeometry(), scale);
                const float frameW = float(std::max(1.0, snappedFrame.width() * scale));
                const float frameH = float(std::max(1.0, snappedFrame.height() * scale));
                const float rPx = std::min(float(pit->radiusDip * scale), 0.5f * std::min(frameW, frameH));
                const float spreadDip = w->isTooltip() ? kShadowSpreadDip : kMenuShadowSpreadDip;
                const float offsetDip = w->isTooltip() ? kFramelessShadowOffsetYDip : kMenuShadowOffsetYDip;
                const double padPx = (double(spreadDip) + 2.0) * scale;
                const double offYPx = double(offsetDip) * scale;
                const QRectF quadLocalScaled(-padPx,
                                             -(padPx - offYPx),
                                             double(frameW) + 2.0 * padPx,
                                             double(frameH) + 2.0 * padPx);

                QMatrix4x4 mvp = viewport.projectionMatrix();
                mvp.translate(float(std::round(w->x() * scale)), float(std::round(w->y() * scale)));
                mvp *= data.toMatrix(scale);

                FramelessShadowUniforms su;
                su.mvp = mvp;
                su.frameCenterAndHalfExtentsPx = QVector4D(0.5f * frameW, 0.5f * frameH, 0.5f * frameW, 0.5f * frameH);
                su.cornerRadiusPx = QVector4D(rPx, rPx, rPx, rPx);
                su.shadowParams = QVector3D(float(spreadDip * scale),
                    w->isTooltip() ? kTooltipShadowPeakAlpha : kPopupShadowPeakAlpha, float(offYPx));
                su.windowOpacity = effOpacity;

                m_shaders->drawFramelessShadow(quadLocalScaled, su, renderTarget.colorDescription(), scissorRegion, clip);
            }
        }

        renderAcrylicBackdrop(renderTarget, viewport, w, mask, deviceRegion, data);
        return callBaseBoolOrVoid([&] {
            return KWin::OffscreenEffect::drawWindow(renderTarget, viewport, w, mask, deviceRegion, data);
        });
    }
    it->lastPaintedOpacity = effOpacity;

    // Path B: Managed normal/dialog/CSD/frameless windows (OffscreenEffect):
    // In KWin 6.8 OffscreenEffect, position0 == (0, 0) at snappedFrame.topLeft() and
    // position0 == (frameW, frameH) at snappedFrame.bottomRight().
    // Aurorae and Kvantum share the identical wallpaper-derived Mica base color generated by
    // core/materials/window-frames.py across normal, maximized, restored, snapped, active,
    // and inactive states; never override only the Aurorae titlebar band here.
    const KWin::RectF snappedFrame = KWin::snapToPixels(w->frameGeometry(), scale);

    const float frameW = float(std::max(1.0, snappedFrame.width() * scale));
    const float frameH = float(std::max(1.0, snappedFrame.height() * scale));

    const float maxRadiusPx = 0.5f * std::min(frameW, frameH);
    const QVector4D radiusPx(
        std::min(float(it->currentRadiiDip.x() * scale), maxRadiusPx),
        std::min(float(it->currentRadiiDip.y() * scale), maxRadiusPx),
        std::min(float(it->currentRadiiDip.z() * scale), maxRadiusPx),
        std::min(float(it->currentRadiiDip.w() * scale), maxRadiusPx));

    const float activeT = std::clamp(it->currentActiveWeight, 0.0f, 1.0f);
    const float smokeT = std::clamp(it->currentSmokeWeight, 0.0f, 1.0f);
    const float shadowPeak = kInactiveShadowPeakAlpha
        + (kActiveShadowPeakAlpha - kInactiveShadowPeakAlpha) * activeT;
    const float shadowSpreadPx = float(kShadowSpreadDip * scale);

    if (it->hasFramelessShadow && !radiiAllZero(radiusPx)) {
        const double padPx = (double(kShadowSpreadDip) + 2.0) * scale;
        const double offYPx = double(kFramelessShadowOffsetYDip) * scale;
        const QRectF quadLocalScaled(-padPx,
                                     -(padPx - offYPx),
                                     double(frameW) + 2.0 * padPx,
                                     double(frameH) + 2.0 * padPx);

        QMatrix4x4 mvp = viewport.projectionMatrix();
        mvp.translate(float(std::round(w->x() * scale)), float(std::round(w->y() * scale)));
        mvp *= data.toMatrix(scale);

        FramelessShadowUniforms su;
        su.mvp = mvp;
        su.frameCenterAndHalfExtentsPx = QVector4D(
            0.5f * frameW,
            0.5f * frameH,
            0.5f * frameW,
            0.5f * frameH);
        su.cornerRadiusPx = radiusPx;
        su.shadowParams = QVector3D(shadowSpreadPx, shadowPeak, float(offYPx));
        su.windowOpacity = float(w->opacity() * data.opacity());

        m_shaders->drawFramelessShadow(quadLocalScaled, su, renderTarget.colorDescription(), scissorRegion, clip);
    }

    WindowCornerUniforms wu;
    wu.frameSizePx = QVector2D(frameW, frameH);
    wu.cornerRadiusPx = radiusPx;
    wu.borderColor = lerpColor(m_inactiveBorderColor, m_activeBorderColor, activeT);
    wu.borderThicknessPx = radiiAllZero(radiusPx) ? 0.0f : float(std::max(1.0, double(kBorderThicknessDip) * scale));
    wu.shadowSpreadPx = shadowSpreadPx;
    wu.shadowPeakAlpha = shadowPeak;
    if (w->hasDecoration()) {
        wu.shadowMode = 1.0f;
    } else if (!it->hasFramelessShadow) {
        wu.shadowMode = 2.0f;
    } else {
        wu.shadowMode = 0.0f;
    }
    wu.smokeAlpha = smokeT * kSmokeDimPeakAlpha;

    m_shaders->applyWindowUniforms(wu);

    const GLboolean blendWasEnabled = glIsEnabled(GL_BLEND);
    if (!blendWasEnabled) {
        glEnable(GL_BLEND);
        glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);
    }

    const bool ok = callBaseBoolOrVoid([&] {
        return KWin::OffscreenEffect::drawWindow(renderTarget, viewport, w, mask, deviceRegion, data);
    });

    if (!blendWasEnabled) {
        glDisable(GL_BLEND);
    }
    return ok;
}

} // namespace WindowsModern

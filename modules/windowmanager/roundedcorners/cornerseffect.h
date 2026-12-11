/*
    SPDX-FileCopyrightText: 2021-2025 Matin Lotfaliei <matinlotfali@gmail.com>
    SPDX-FileCopyrightText: 2026 Windows Modern contributors
    SPDX-License-Identifier: GPL-3.0-or-later

    Adapted from KDE-Rounded-Corners (https://github.com/matinlotfali/KDE-Rounded-Corners)
    for Windows 11 26H2 Build 26300.9974 compositor window rounded corners, 1px surface/accent
    border strokes, DirectComposition Mica / AcrylicLuminosity / Smoke materials, and zero-seam
    elevation shadows on KWin 6.8+.
*/
#pragma once

#include "cornersshader.h"

#include <effect/offscreeneffect.h>
#include <scene/borderradius.h>

#include <KConfigWatcher>
#include <QColor>
#include <QHash>
#include <QImage>
#include <QList>
#include <QMetaObject>
#include <QPointer>
#include <QRectF>
#include <QSet>
#include <QString>
#include <QVector4D>

#include <chrono>
#include <cstdint>
#include <memory>
#include <type_traits>
#include <vector>

class QQuickItem;

namespace KWin
{
class GLFramebuffer;
class GLTexture;
}

namespace WindowsModern
{

struct AcrylicBackdropSnapshot;

struct TrackedWindowState {
    QVector4D targetRadiiDip{8.0f, 8.0f, 8.0f, 8.0f};   // (TL, TR, BL, BR) in logical DIPs
    QVector4D currentRadiiDip{8.0f, 8.0f, 8.0f, 8.0f};  // smoothly animated on tile/maximize transitions
    float targetActiveWeight = 0.0f;                    // 1.0 = active, 0.0 = inactive
    float currentActiveWeight = 0.0f;
    float targetSmokeWeight = 0.0f;                     // 1.0 = dimmed by active modal child (#4D000000)
    float currentSmokeWeight = 0.0f;
    float lastPaintedOpacity = 1.0f;
    bool redirected = false;
    bool radiusOverridden = false;
    bool forceBlurOverridden = false;
    bool hasFramelessShadow = false;
    bool initialized = false;
    KWin::BorderRadius savedBorderRadius;
    KWin::RectF lastShadowRepaintRect;
};

struct TrackedPopupState {
    float radiusDip = 8.0f;
    float lastPaintedOpacity = 0.0f;
    bool radiusOverridden = false;
    bool hasAnalyticalShadow = false;
    bool supersededByNewMenu = false;
    KWin::BorderRadius savedBorderRadius;
    KWin::RectF lastShadowRepaintRect;
};

struct TrackedSlidePopupState {
    int location = 3;
    int offset = 0;
    bool hasExplicitSlide = false;
    bool supersededByNewPopup = false;
    bool slideCompleted = false;
    KWin::RectF lastSlideRepaintRect;
};

struct OverviewDockAttachment {
    QPointer<QQuickItem> thumbnailItem;
    QPointer<QQuickItem> backdropItem;
    QRectF lastDockScreenRect;
    bool layerForced = false;
    bool savedLayerEnabled = false;
    uint64_t appliedGeneration = 0;
};

class WindowsModernCornersEffect : public KWin::OffscreenEffect
{
    Q_OBJECT

public:
    using EffectPaintResult = std::invoke_result_t<
        decltype(&KWin::Effect::paintWindow),
        KWin::Effect *,
        const KWin::RenderTarget &,
        const KWin::RenderViewport &,
        KWin::EffectWindow *,
        int,
        const KWin::Region &,
        KWin::WindowPaintData &>;

    using OffscreenDrawResult = std::invoke_result_t<
        decltype(&KWin::Effect::drawWindow),
        KWin::Effect *,
        const KWin::RenderTarget &,
        const KWin::RenderViewport &,
        KWin::EffectWindow *,
        int,
        const KWin::Region &,
        KWin::WindowPaintData &>;

    explicit WindowsModernCornersEffect();
    ~WindowsModernCornersEffect() override;

    static bool supported();

    void reconfigure(ReconfigureFlags flags) override;
    bool isActive() const override;
    bool blocksDirectScanout() const override;
    int requestedEffectChainPosition() const override;

    void prePaintScreen(KWin::ScreenPrePaintData &data) override;
    void postPaintScreen() override;
    void prePaintWindow(KWin::RenderView *view, KWin::EffectWindow *w, KWin::WindowPrePaintData &data) override;
    EffectPaintResult paintWindow(const KWin::RenderTarget &renderTarget,
                                  const KWin::RenderViewport &viewport,
                                  KWin::EffectWindow *w,
                                  int mask,
                                  const KWin::Region &deviceRegion,
                                  KWin::WindowPaintData &data) override;
    OffscreenDrawResult drawWindow(const KWin::RenderTarget &renderTarget,
                                   const KWin::RenderViewport &viewport,
                                   KWin::EffectWindow *w,
                                   int mask,
                                   const KWin::Region &deviceRegion,
                                   KWin::WindowPaintData &data) override;

private Q_SLOTS:
    void handleWindowAdded(KWin::EffectWindow *w);
    void handleWindowClosed(KWin::EffectWindow *w);
    void handleWindowDeleted(KWin::EffectWindow *w);
    void handleWindowActivated(KWin::EffectWindow *w);
    void handleWindowGeometryChanged(KWin::EffectWindow *w);

private:
    bool paintWindowImpl(const KWin::RenderTarget &renderTarget,
                         const KWin::RenderViewport &viewport,
                         KWin::EffectWindow *w,
                         int mask,
                         const KWin::Region &deviceRegion,
                         KWin::WindowPaintData &data);
    bool drawWindowImpl(const KWin::RenderTarget &renderTarget,
                        const KWin::RenderViewport &viewport,
                        KWin::EffectWindow *w,
                        int mask,
                        const KWin::Region &deviceRegion,
                        KWin::WindowPaintData &data);
    void reloadAppearanceTokens();
    void ensureWallpaperTexture();
    void rebuildTaskbarOverviewImage();
    void syncOverviewDockBackdrops();
    void cleanupOverviewDockBackdrops();
    bool ensureBackdropScratch(int widthPx, int heightPx);
    bool ensureBlurFallbackScratch(int widthPx, int heightPx);
    void refreshModalSmokeStates();

    bool hasClientSideBufferMargin(const KWin::EffectWindow *w) const;
    bool hasTranslucentUnfilledBuffer(const KWin::EffectWindow *w) const;
    bool isClientSidePopupApp(const KWin::EffectWindow *w) const;
    bool isFramelessMenuOrTipPopup(const KWin::EffectWindow *w) const;
    bool shouldManageWindow(const KWin::EffectWindow *w) const;
    bool shouldManageFramelessPopup(const KWin::EffectWindow *w) const;
    bool shouldApplyAcrylicPass(const KWin::EffectWindow *w) const;
    void applyPopupForceBlurRole(KWin::EffectWindow *w) const;

    QVector4D computeTargetRadiiDip(const KWin::EffectWindow *w) const;
    bool needsFramelessAnalyticalShadow(const KWin::EffectWindow *w) const;
    KWin::RectF framelessShadowLogicalRect(const KWin::EffectWindow *w) const;

    void syncWindowState(KWin::EffectWindow *w, bool immediate = false);
    void releaseWindowState(KWin::EffectWindow *w);
    void syncPopupState(KWin::EffectWindow *w);
    void releasePopupState(KWin::EffectWindow *w);
    void syncSlidePopupState(KWin::EffectWindow *w);
    void disconnectWindowSignals(KWin::EffectWindow *w);

    std::vector<KWin::RectF> extractAcrylicCardsLocal(const KWin::EffectWindow *w,
                                                      int mask,
                                                      bool *usedCachedCards = nullptr) const;
    void renderAcrylicBackdrop(const KWin::RenderTarget &renderTarget,
                               const KWin::RenderViewport &viewport,
                               KWin::EffectWindow *w,
                               int mask,
                               const KWin::Region &deviceRegion,
                               const KWin::WindowPaintData &data);

    std::unique_ptr<CornersShaderManager> m_shaders;
    std::unique_ptr<KWin::GLTexture> m_taskbarWallpaperTex;
    std::unique_ptr<KWin::GLTexture> m_backdropTex;
    std::unique_ptr<KWin::GLFramebuffer> m_backdropFbo;
    std::unique_ptr<KWin::GLTexture> m_blurFallbackTex;
    std::unique_ptr<KWin::GLFramebuffer> m_blurFallbackFbo;

    KConfigWatcher::Ptr m_globalsWatcher;
    KConfigWatcher::Ptr m_kwinWatcher;
    KConfigWatcher::Ptr m_appletsWatcher;

    QHash<KWin::EffectWindow *, TrackedWindowState> m_windows;
    QHash<KWin::EffectWindow *, TrackedPopupState> m_popups;
    QHash<KWin::EffectWindow *, TrackedSlidePopupState> m_slidePopups;
    mutable QHash<const KWin::EffectWindow *, std::vector<KWin::RectF>> m_popupCardsCache;
    QHash<const KWin::EffectWindow *, std::shared_ptr<AcrylicBackdropSnapshot>> m_flyoutBackdrops;
    mutable QHash<const KWin::EffectWindow *, int8_t> m_clientPopupCache;
    QHash<KWin::EffectWindow *, OverviewDockAttachment> m_overviewDocks;
    QHash<KWin::EffectWindow *, QList<QMetaObject::Connection>> m_windowConnections;

    QImage m_taskbarBlurredWallpaper;
    QImage m_taskbarOverviewPreVeil;
    uint64_t m_taskbarOverviewGeneration = 0;

    bool m_darkMode = true;
    bool m_transparencyEnabled = true;
    bool m_blurEnabled = true;
    bool m_smokeFallbackEnabled = false;
    bool m_borderUsesAccent = false;
    bool m_taskbarUsesAccent = false;
    bool m_wallpaperDirty = true;
    QString m_cachedWallpaperKey;

    QColor m_activeBorderColor{0x3F, 0x3F, 0x3F, 0xFF};
    QColor m_inactiveBorderColor{0x2A, 0x2A, 0x2A, 0xFF};
    QColor m_taskbarAccentColor;

    std::chrono::steady_clock::time_point m_lastTick{};
    bool m_hasTick = false;
};

} // namespace WindowsModern

// SPDX-FileCopyrightText: 2015 Marco Martin <mart@kde.org>
// SPDX-License-Identifier: GPL-2.0-or-later
#include "popupeffects.h"

#include <cmath>
#include <utility>

#include <QCoreApplication>
#include <QDir>
#include <QEvent>
#include <QFileInfo>
#include <QPainterPath>
#include <QPlatformSurfaceEvent>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegion>
#include <QSet>
#include <QStandardPaths>
#include <QTimer>

#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>
#include <KWindowEffects>

using namespace Qt::StringLiterals;

namespace
{
// QQuickItem::isVisible() remains false on newly shown QQuickWindows until Wayland
// delivers QExposeEvent. Check the explicit QML item visibility chain up to the
// window's contentItem so initial Show / onVisibleChanged commits never drop blur.
bool isItemVisibleInWindow(const QQuickItem *item, const QQuickWindow *window)
{
    if (!item || !window || item->window() != window) {
        return false;
    }
    if (window->isExposed()) {
        return item->isVisible();
    }
    const QQuickItem *root = window->contentItem();
    for (const QQuickItem *cur = item; cur && cur != root; cur = cur->parentItem()) {
        if (!cur->property("visible").toBool()) {
            return false;
        }
    }
    return true;
}
// Reflect the committed blur state back to custom cards after expose/layout.
void publishAcrylicState(QQuickItem *content, bool enabled)
{
    if (content && content->metaObject()->indexOfProperty("wmPopupAcrylicActive") >= 0
        && content->property("wmPopupAcrylicActive").toBool() != enabled) {
        content->setProperty("wmPopupAcrylicActive", enabled);
    }
}
} // namespace

PopupEffects::~PopupEffects()
{
    for (auto it = m_trackedWindows.begin(); it != m_trackedWindows.end(); ++it) {
        clearCardConnections(*it);
        QObject::disconnect(it->frameSyncConnection);
        QObject::disconnect(it->destroyConnection);
        if (QQuickWindow *win = it.key()) {
            win->removeEventFilter(this);
        }
    }
    m_trackedWindows.clear();
}

bool PopupEffects::transparencyEffectsEnabled()
{
    const QString dataDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    for (const QString &candidate : {
        dataDir.isEmpty() ? QString() : dataDir + u"/windows-modern/transparency-off"_s,
        QDir::homePath() + u"/.local/share/windows-modern/transparency-off"_s,
    }) {
        if (candidate.isEmpty())
            continue;
        const QFileInfo info(candidate);
        if (info.exists() || info.isSymLink())
            return false;
    }
    return true;
}

void PopupEffects::refreshTransparencyWatch()
{
    QSet<QString> wanted;
    const QString dataDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    for (const QString &base : {dataDir, QDir::homePath() + u"/.local/share"_s}) {
        if (base.isEmpty())
            continue;
        const QString wmDir = base + u"/windows-modern"_s;
        const QString marker = wmDir + u"/transparency-off"_s;
        if (QFileInfo(marker).isFile())
            wanted.insert(marker);
        if (QFileInfo(wmDir).isDir())
            wanted.insert(wmDir);
        else if (QFileInfo(base).isDir())
            wanted.insert(base);
    }
    const auto current = m_transparencyWatcher.files() + m_transparencyWatcher.directories();
    for (const auto &path : current) {
        if (!wanted.remove(path))
            m_transparencyWatcher.removePath(path);
    }
    if (!wanted.isEmpty())
        m_transparencyWatcher.addPaths(wanted.values());
}

void PopupEffects::startMonitoring()
{
    if (m_blurConfigWatcher)
        return;
    // KConfig notifications are event driven; do not alter KWin's settings.
    const auto config = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::NoGlobals);
    m_blurConfigured = KConfigGroup(config, QStringLiteral("Plugins")).readEntry("blurEnabled", true);
    m_transparencyAllowed = transparencyEffectsEnabled();
    m_blurConfigWatcher = KConfigWatcher::create(config);
    connect(m_blurConfigWatcher.data(), &KConfigWatcher::configChanged, this,
            [this](const KConfigGroup &group, const QByteArrayList &names) {
        if (group.name() == u"Plugins" && names.contains(QByteArrayLiteral("blurEnabled"))) {
            m_blurConfigured = group.readEntry("blurEnabled", true);
            for (auto it = m_trackedWindows.begin(); it != m_trackedWindows.end(); ++it)
                it->hasAppliedBlurState = false;
            Q_EMIT preferencesChanged();
        }
    });
    auto onTransparencyChanged = [this](const QString &) {
        refreshTransparencyWatch();
        const bool allowed = transparencyEffectsEnabled();
        if (m_transparencyAllowed == allowed)
            return;
        m_transparencyAllowed = allowed;
        for (auto it = m_trackedWindows.begin(); it != m_trackedWindows.end(); ++it)
            it->hasAppliedBlurState = false;
        Q_EMIT preferencesChanged();
    };
    connect(&m_transparencyWatcher, &QFileSystemWatcher::fileChanged, this, onTransparencyChanged);
    connect(&m_transparencyWatcher, &QFileSystemWatcher::directoryChanged, this, onTransparencyChanged);
    refreshTransparencyWatch();
}

PopupEffects::TrackedWindow &PopupEffects::ensureTrackedWindow(QQuickWindow *window)
{
    const bool alreadyTracked = m_trackedWindows.contains(window);
    TrackedWindow &entry = m_trackedWindows[window];
    if (!alreadyTracked) {
        window->installEventFilter(this);
        QPointer<QQuickWindow> guarded(window);
        entry.frameSyncConnection = connect(
            window, &QQuickWindow::afterAnimating, this, [this, guarded]() {
                auto *win = guarded.data();
                if (!win || !win->isVisible()) {
                    return;
                }
                auto it = m_trackedWindows.find(win);
                if (it != m_trackedWindows.end() && it->blurEnabled) {
                    const bool force = std::exchange(it->forceNextFrameBlur, false);
                    applyTrackedBlur(win, force);
                }
            });
        entry.destroyConnection = connect(window, &QObject::destroyed, this, [this, window]() {
            auto it = m_trackedWindows.find(window);
            if (it != m_trackedWindows.end()) {
                clearCardConnections(*it);
                QObject::disconnect(it->frameSyncConnection);
                m_trackedWindows.erase(it);
            }
            m_forwardingSlideEvent.remove(window);
        });
    }
    return entry;
}

void PopupEffects::clearCardConnections(TrackedWindow &entry)
{
    for (const QMetaObject::Connection &conn : std::as_const(entry.cardConnections)) {
        QObject::disconnect(conn);
    }
    entry.cardConnections.clear();
}

void PopupEffects::rebuildCardConnections(QQuickWindow *window, TrackedWindow &entry)
{
    clearCardConnections(entry);
    if (!window || !entry.blurEnabled) {
        return;
    }
    QPointer<QQuickWindow> guarded(window);
    auto syncNow = [this, guarded]() {
        if (auto *win = guarded.data(); win && win->isVisible() && m_trackedWindows.contains(win)) {
            applyTrackedBlur(win, false);
        }
    };
    QSet<QQuickItem *> watchedItems;
    if (QQuickItem *content = entry.content.data()) {
        watchedItems.insert(content);
    }
    for (const auto &ptr : std::as_const(entry.cards)) {
        if (QQuickItem *card = ptr.data()) {
            watchedItems.insert(card);
        }
    }
    for (QQuickItem *item : std::as_const(watchedItems)) {
        entry.cardConnections.append(connect(item, &QQuickItem::xChanged, this, syncNow));
        entry.cardConnections.append(connect(item, &QQuickItem::yChanged, this, syncNow));
        entry.cardConnections.append(connect(item, &QQuickItem::widthChanged, this, syncNow));
        entry.cardConnections.append(connect(item, &QQuickItem::heightChanged, this, syncNow));
        entry.cardConnections.append(connect(item, &QQuickItem::visibleChanged, this, syncNow));
    }
}

void PopupEffects::releaseIfUntracked(QQuickWindow *window)
{
    auto it = m_trackedWindows.find(window);
    if (it == m_trackedWindows.end()) {
        return;
    }
    if (!it->blurEnabled && !it->hasSlide) {
        clearCardConnections(*it);
        QObject::disconnect(it->frameSyncConnection);
        QObject::disconnect(it->destroyConnection);
        m_trackedWindows.erase(it);
        m_forwardingSlideEvent.remove(window);
        window->removeEventFilter(this);
    }
}

void PopupEffects::applyTrackedSlide(QQuickWindow *window)
{
    if (!window) {
        return;
    }
    const auto it = m_trackedWindows.constFind(window);
    if (it == m_trackedWindows.constEnd() || !it->hasSlide) {
        return;
    }
    KWindowEffects::slideWindow(window, it->slideLocation, std::max(0, it->slideOffset));
}

void PopupEffects::setPanelPopupSlide(QQuickItem *content, int plasmaLocation, int offset)
{
    auto *window = content ? content->window() : nullptr;
    if (!window) {
        return;
    }
    KWindowEffects::SlideFromLocation loc = KWindowEffects::BottomEdge;
    switch (plasmaLocation) {
    case 3: // Plasma::Types::TopEdge
        loc = KWindowEffects::TopEdge;
        break;
    case 4: // Plasma::Types::BottomEdge
        loc = KWindowEffects::BottomEdge;
        break;
    case 5: // Plasma::Types::LeftEdge
        loc = KWindowEffects::LeftEdge;
        break;
    case 6: // Plasma::Types::RightEdge
        loc = KWindowEffects::RightEdge;
        break;
    default:
        break;
    }
    TrackedWindow &entry = ensureTrackedWindow(window);
    entry.content = content;
    entry.hasSlide = true;
    entry.slideLocation = loc;
    entry.slideOffset = std::max(0, offset);
    applyTrackedSlide(window);
    // Keep PopupEffects ahead of KWindowEffects' internal Wayland WindowEffects filter
    // (installed lazily by slideWindow) so re-dispatched events run each filter once.
    window->installEventFilter(this);
}

void PopupEffects::setNotificationPopupSlide(QQuickItem *content, int offset, bool leftEdge)
{
    auto *window = content ? content->window() : nullptr;
    if (!window) {
        return;
    }
    TrackedWindow &entry = ensureTrackedWindow(window);
    entry.content = content;
    entry.hasSlide = true;
    entry.slideLocation = leftEdge ? KWindowEffects::LeftEdge : KWindowEffects::RightEdge;
    entry.slideOffset = std::max(0, offset);
    applyTrackedSlide(window);
    window->installEventFilter(this);
}

bool PopupEffects::applyTrackedBlur(QQuickWindow *window, bool force)
{
    if (!window || (!window->isVisible() && window->handle() == nullptr)) {
        return false;
    }
    auto it = m_trackedWindows.find(window);
    if (it == m_trackedWindows.end() || !it->blurEnabled) {
        if (force || (it != m_trackedWindows.end() && (!it->hasAppliedBlurState || it->lastAppliedBlurEnabled))) {
            KWindowEffects::enableBlurBehind(window, false);
            if (it != m_trackedWindows.end()) {
                it->hasAppliedBlurState = true;
                it->lastAppliedBlurEnabled = false;
                it->lastAppliedMask = QRegion();
            }
        }
        return false;
    }
    const auto &cards = it->cards;
    const qreal radius = it->radius;

    // Preferences are maintained by the existing config and file watchers.
    // Availability is still checked live because the compositor can change.
    const bool preferenceAllowed = m_transparencyAllowed && m_blurConfigured
        && KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);

    QRect effectiveWindowRect(QPoint(0, 0), window->size());
    // During synchronous QEvent::Show (e.g. switching from 626 DIP Start to 758 DIP
    // Search), QML rootItem/dialogBlurSurface already holds the target size before
    // PlasmaQuick::Dialog finishes resizing QQuickWindow::size(). Unite with positive
    // content bounds so the initial Wayland blur commit never clips the right strip.
    if (QQuickItem *content = it->content.data(); content && content->window() == window) {
        const QRect contentSceneRect = content->mapRectToScene(content->boundingRect()).toAlignedRect();
        if (contentSceneRect.width() > 0 && contentSceneRect.height() > 0) {
            effectiveWindowRect = effectiveWindowRect.united(
                QRect(0, 0, std::max(effectiveWindowRect.width(), contentSceneRect.right() + 1),
                      std::max(effectiveWindowRect.height(), contentSceneRect.bottom() + 1)));
        }
    }
    QList<QRectF> cardBounds;
    cardBounds.reserve(cards.size());
    QSet<QQuickItem *> seen;
    const bool validGeometry = !cards.isEmpty() && std::isfinite(radius) && radius >= 0;
    for (const auto &ptr : cards) {
        QQuickItem *item = ptr.data();
        if (!isItemVisibleInWindow(item, window)) {
            continue;
        }
        if (seen.contains(item))
            continue;
        seen.insert(item);
        const QRectF bounds = item->mapRectToScene(item->boundingRect());
        if (!bounds.isValid() || !std::isfinite(bounds.left()) || !std::isfinite(bounds.top())
            || !std::isfinite(bounds.right()) || !std::isfinite(bounds.bottom())) {
            continue;
        }
        cardBounds.append(bounds);
        const QRect cardRect = bounds.toAlignedRect();
        if (cardRect.left() >= -2 && cardRect.top() >= -2
            && cardRect.width() > 0 && cardRect.height() > 0) {
            effectiveWindowRect = effectiveWindowRect.united(
                QRect(0, 0, std::max(effectiveWindowRect.width(), cardRect.right() + 1),
                      std::max(effectiveWindowRect.height(), cardRect.bottom() + 1)));
        }
    }

    const QRectF windowBounds(effectiveWindowRect);
    const bool allowed = preferenceAllowed && validGeometry && !effectiveWindowRect.isEmpty()
        && !cardBounds.isEmpty();
    // Compare scene-space geometry before polygonizing rounded paths. Keep
    // afterAnimating for ancestor transforms, and force reassertion on native
    // window events even when the cached mask is unchanged.
    if (it->hasAppliedBlurState && it->lastMaskAllowed == allowed
        && it->lastMaskWindowRect == effectiveWindowRect
        && it->lastMaskCardBounds == cardBounds && it->lastMaskRadius == radius) {
        if (force) {
            KWindowEffects::enableBlurBehind(window, it->lastAppliedBlurEnabled, it->lastAppliedMask);
            publishAcrylicState(it->content.data(), it->lastAppliedBlurEnabled);
        }
        return it->lastAppliedBlurEnabled;
    }
    it->lastMaskAllowed = allowed;
    it->lastMaskWindowRect = effectiveWindowRect;
    it->lastMaskCardBounds = cardBounds;
    it->lastMaskRadius = radius;

    bool enabled = allowed;
    QRegion mask;
    if (enabled) {
        QPainterPath clip;
        clip.addRect(windowBounds);
        for (const QRectF &bounds : std::as_const(cardBounds)) {
            if (!bounds.intersects(windowBounds)) {
                continue;
            }
            // Use window-local logical pixels, including fractional scales.
            // Inset by 1.0px before integer polygonization (qRound) so KWin's
            // discrete QRegion stays tucked behind the 1px antialiased border.
            const QRectF inset = bounds.width() > 2.0 && bounds.height() > 2.0
                ? bounds.adjusted(1.0, 1.0, -1.0, -1.0)
                : bounds;
            const qreal corner = qMin(qMax(qreal(0), radius - 1.0),
                                      qMin(inset.width(), inset.height()) / 2);
            QPainterPath path;
            path.addRoundedRect(inset, corner, corner);
            if (!windowBounds.contains(inset)) {
                path = path.intersected(clip);
            }
            const QRegion card = QRegion(path.toFillPolygon().toPolygon(), Qt::WindingFill)
                .intersected(effectiveWindowRect);
            if (card.isEmpty()) {
                continue;
            }
            mask |= card;
        }
    }
    // An empty QRegion means whole-window blur in KWindowEffects.
    // Explicitly disable in that case so the desktop gap stays clear.
    enabled = enabled && !mask.isEmpty();
    const QRegion targetMask = enabled ? mask : QRegion();
    if (!force && it->hasAppliedBlurState
        && it->lastAppliedBlurEnabled == enabled && it->lastAppliedMask == targetMask) {
        publishAcrylicState(it->content.data(), enabled);
        return enabled;
    }
    it->hasAppliedBlurState = true;
    it->lastAppliedBlurEnabled = enabled;
    it->lastAppliedMask = targetMask;
    KWindowEffects::enableBlurBehind(window, enabled, targetMask);
    publishAcrylicState(it->content.data(), enabled);
    return enabled;
}

void PopupEffects::scheduleReassert(QQuickWindow *window, bool reassertSlide)
{
    auto it = m_trackedWindows.find(window);
    if (it == m_trackedWindows.end() || (!it->blurEnabled && !it->hasSlide)) {
        return;
    }
    it->slideReassertPending |= reassertSlide;
    if (it->reassertQueued)
        return;
    it->reassertQueued = true;
    it->forceNextFrameBlur = true;
    QPointer<QQuickWindow> guarded(window);
    QTimer::singleShot(0, this, [this, guarded]() {
        auto *win = guarded.data();
        if (!win) {
            return;
        }
        auto entry = m_trackedWindows.find(win);
        if (entry == m_trackedWindows.end()) {
            return;
        }
        entry->reassertQueued = false;
        const bool reassertSlide = std::exchange(entry->slideReassertPending, false);
        if (win->isVisible()) {
            if (reassertSlide)
                applyTrackedSlide(win);
            if (entry->blurEnabled) {
                // Force=true because libplasma's DialogPrivate::updateTheme clears
                // KWindowEffects::enableBlurBehind on NoBackground dialogs (Win+A / Win+N)
                // without PopupEffects knowing.
                entry->forceNextFrameBlur = true;
                applyTrackedBlur(win, true);
            }
        }
    });
}

bool PopupEffects::eventFilter(QObject *watched, QEvent *event)
{
    auto *window = qobject_cast<QQuickWindow *>(watched);
    if (window && m_trackedWindows.contains(window)) {
        switch (event->type()) {
        case QEvent::PlatformSurface: {
            // Never consume PlatformSurface: PlasmaShellWaylandIntegration::eventFilter
            // and KF6WindowSystemKWaylandPlugin (WindowEffects / WindowShadow) must observe
            // SurfaceCreated first to construct org_kde_plasma_surface and wl_surface wrappers.
            // Dispatch to all sibling filters first, then synchronously attach slide & blur so
            // KWin receives org_kde_kwin_slide and org_kde_kwin_blur before the very first commit.
            auto *surfaceEvent = static_cast<QPlatformSurfaceEvent *>(event);
            if (surfaceEvent->surfaceEventType() == QPlatformSurfaceEvent::SurfaceCreated
                && !m_forwardingSlideEvent.contains(window)) {
                QPointer<QQuickWindow> guarded(window);
                m_forwardingSlideEvent.insert(window);
                window->removeEventFilter(this);
                QCoreApplication::sendEvent(window, event);
                if (QQuickWindow *win = guarded.data()) {
                    m_forwardingSlideEvent.remove(win);
                    auto it = m_trackedWindows.find(win);
                    if (it != m_trackedWindows.end()) {
                        it->hasAppliedBlurState = false;
                        it->lastAppliedMask = QRegion();
                        it->forceNextFrameBlur = true;
                        applyTrackedSlide(win);
                        if (it->blurEnabled) {
                            applyTrackedBlur(win, true);
                        }
                        scheduleReassert(win, true);
                        win->installEventFilter(this);
                    }
                } else {
                    m_forwardingSlideEvent.remove(window);
                }
                return true;
            }
            break;
        }
        case QEvent::Show:
        case QEvent::Hide:
        case QEvent::Resize:
        case QEvent::Expose: {
            if (!m_forwardingSlideEvent.contains(window)) {
                // PlasmaQuick::Dialog::event(Show/Hide/Expose) overwrites KWindowEffects::slideWindow
                // (with offset = -1) and KWindowEffects::enableBlurBehind(false) on NoBackground
                // dialogs (Win+A & Win+N). Temporarily detach this filter and dispatch via
                // QCoreApplication::sendEvent so ALL sibling filters (PlasmaShellWaylandIntegration,
                // WindowEffects, WindowShadow, WindowResizeHandler, EdgeEventForwarder) and
                // Dialog::event() run in exact Qt order first; then synchronously re-assert our
                // slide offset and rounded card blur mask before Wayland commits the frame.
                QPointer<QQuickWindow> guarded(window);
                m_forwardingSlideEvent.insert(window);
                window->removeEventFilter(this);
                QCoreApplication::sendEvent(window, event);
                if (QQuickWindow *win = guarded.data()) {
                    m_forwardingSlideEvent.remove(win);
                    auto it = m_trackedWindows.find(win);
                    if (it != m_trackedWindows.end()) {
                        // Dialog resize updates its blur/theme, not its slide.
                        // Keep the existing animation hint during a content resize.
                        if (event->type() != QEvent::Resize)
                            applyTrackedSlide(win);
                        if (event->type() == QEvent::Hide) {
                            it->hasAppliedBlurState = false;
                            it->lastAppliedMask = QRegion();
                            it->forceNextFrameBlur = false;
                        } else if (win->isVisible()) {
                            it->forceNextFrameBlur = true;
                            if (it->blurEnabled) {
                                applyTrackedBlur(win, true);
                            }
                            scheduleReassert(win, event->type() != QEvent::Resize);
                        }
                        win->installEventFilter(this);
                    }
                } else {
                    m_forwardingSlideEvent.remove(window);
                }
                return true;
            }
            break;
        }
        default:
            break;
        }
    }
    return QObject::eventFilter(watched, event);
}

bool PopupEffects::setSplitPopupBlur(QQuickItem *content, QQuickItem *first, QQuickItem *second,
                                     qreal radius, bool enabled)
{
    QVariantList cards;
    if (first) {
        cards.append(QVariant::fromValue(first));
    }
    if (second && second != first) {
        cards.append(QVariant::fromValue(second));
    } else if (!first && second) {
        cards.append(QVariant::fromValue(second));
    }
    return setPopupCardsBlur(content, cards, radius, enabled && first != nullptr && second != nullptr);
}

bool PopupEffects::setPopupCardsBlur(QQuickItem *content, const QVariantList &rawCards,
                                     qreal radius, bool enabled)
{
    auto *window = content ? content->window() : nullptr;
    if (!window) {
        return false;
    }
    startMonitoring();
    QList<QPointer<QQuickItem>> parsedCards;
    parsedCards.reserve(rawCards.size());
    for (const QVariant &v : rawCards) {
        auto *item = v.value<QQuickItem *>();
        if (!item) {
            item = qobject_cast<QQuickItem *>(v.value<QObject *>());
        }
        if (!item) {
            enabled = false;
            break;
        }
        parsedCards.append(item);
    }
    if (!enabled || parsedCards.isEmpty()) {
        auto it = m_trackedWindows.find(window);
        if (it != m_trackedWindows.end()) {
            clearCardConnections(*it);
            it->cards.clear();
            it->blurEnabled = false;
            it->hasAppliedBlurState = false;
            it->lastAppliedBlurEnabled = false;
            it->lastAppliedMask = QRegion();
            releaseIfUntracked(window);
        }
        if (window->isVisible() && !content->property("wmNativePopupBackground").toBool()) {
            KWindowEffects::enableBlurBehind(window, false);
        }
        publishAcrylicState(content, false);
        return false;
    }
    TrackedWindow &entry = ensureTrackedWindow(window);
    const bool registrationChanged = !entry.blurEnabled || entry.content.data() != content
        || entry.cards != parsedCards;
    entry.content = content;
    entry.radius = radius;
    entry.blurEnabled = true;
    if (registrationChanged) {
        entry.cards = std::move(parsedCards);
        rebuildCardConnections(window, entry);
    }
    if (!window->isVisible()) {
        entry.hasAppliedBlurState = false;
        if (window->handle() != nullptr) {
            applyTrackedBlur(window, true);
        }
        window->installEventFilter(this);
        scheduleReassert(window);
        return m_transparencyAllowed && m_blurConfigured
            && KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
    }
    // A Plasma NoBackground update can clear even an unchanged mask.
    // Keep the first immediate reassert and final deferred/frame reassert,
    // but coalesce repeated same-turn calls from overlapping QML handlers.
    const bool applied = applyTrackedBlur(window, !entry.reassertQueued);
    // Keep PopupEffects ahead of KWindowEffects' lazy Wayland WindowEffects filter
    // even for dialogs (such as overflowDialog) that register blur without slide.
    window->installEventFilter(this);
    scheduleReassert(window);
    return applied;
}

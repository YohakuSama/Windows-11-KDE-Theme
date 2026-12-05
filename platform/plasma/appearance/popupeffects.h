// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QFileSystemWatcher>
#include <QHash>
#include <QList>
#include <QMetaObject>
#include <QObject>
#include <QPointer>
#include <QRegion>
#include <QRect>
#include <QRectF>
#include <QSet>
#include <QVariantList>
#include <KConfigWatcher>
#include <KWindowEffects>

class QQuickItem;
class QQuickWindow;

// Native KWin effects and settings observation, independent of popup
// focus policy and the tray's child-applet model.
class Q_DECL_HIDDEN PopupEffects final : public QObject
{
    Q_OBJECT

public:
    ~PopupEffects() override;
    void startMonitoring();
    void setPanelPopupSlide(QQuickItem *content, int plasmaLocation, int offset);
    void setNotificationPopupSlide(QQuickItem *content, int offset = 0, bool leftEdge = false);
    bool setSplitPopupBlur(QQuickItem *content, QQuickItem *first, QQuickItem *second,
                           qreal radius, bool enabled);
    bool setPopupCardsBlur(QQuickItem *content, const QVariantList &cards,
                           qreal radius, bool enabled);
    static bool transparencyEffectsEnabled();

Q_SIGNALS:
    void preferencesChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    struct TrackedWindow {
        QPointer<QQuickItem> content;
        QList<QPointer<QQuickItem>> cards;
        QList<QMetaObject::Connection> cardConnections;
        QMetaObject::Connection frameSyncConnection;
        QMetaObject::Connection destroyConnection;
        QRegion lastAppliedMask;
        QRect lastMaskWindowRect;
        QList<QRectF> lastMaskCardBounds;
        qreal lastMaskRadius = 0;
        bool lastMaskAllowed = false;
        qreal radius = 0;
        bool blurEnabled = false;
        bool hasAppliedBlurState = false;
        bool lastAppliedBlurEnabled = false;
        bool hasSlide = false;
        KWindowEffects::SlideFromLocation slideLocation = KWindowEffects::BottomEdge;
        int slideOffset = 0;
        bool reassertQueued = false;
        bool slideReassertPending = false;
        bool forceNextFrameBlur = false;
    };

    TrackedWindow &ensureTrackedWindow(QQuickWindow *window);
    void clearCardConnections(TrackedWindow &entry);
    void rebuildCardConnections(QQuickWindow *window, TrackedWindow &entry);
    void releaseIfUntracked(QQuickWindow *window);
    void refreshTransparencyWatch();
    void applyTrackedSlide(QQuickWindow *window);
    bool applyTrackedBlur(QQuickWindow *window, bool force = true);
    void scheduleReassert(QQuickWindow *window, bool reassertSlide = false);

    KConfigWatcher::Ptr m_blurConfigWatcher;
    QFileSystemWatcher m_transparencyWatcher;
    bool m_transparencyAllowed = true;
    bool m_blurConfigured = true;
    QHash<QQuickWindow *, TrackedWindow> m_trackedWindows;
    QSet<QQuickWindow *> m_forwardingSlideEvent;
};

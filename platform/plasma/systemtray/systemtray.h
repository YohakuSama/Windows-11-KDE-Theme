/*
    SPDX-FileCopyrightText: 2015 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QAbstractItemModel>
#include <QPointer>
#include <QRect>
#include <QRectF>
#include <QHash>
#include <QVariant>
#include <QWindow>

#include <KConfigWatcher>

#include <Plasma/Containment>

class QAction;
class QQuickItem;
class PanelPopupHost;

namespace Plasma
{
}
class PlasmoidRegistry;
class PlasmoidModel;
class SystemTraySettings;
class StatusNotifierModel;
class SystemTrayModel;
class SortedSystemTrayModel;
class KJob;

class SystemTray : public Plasma::Containment
{
    Q_OBJECT
    Q_PROPERTY(QAbstractItemModel *systemTrayModel READ sortedSystemTrayModel CONSTANT)
    Q_PROPERTY(QAbstractItemModel *configSystemTrayModel READ configSystemTrayModel CONSTANT)

    Q_PROPERTY(bool accessibilityAvailable READ accessibilityAvailable CONSTANT)
    Q_PROPERTY(bool castAvailable READ castAvailable NOTIFY castAvailabilityChanged)

public:
    SystemTray(QObject *parent, const KPluginMetaData &data, const QVariantList &args);
    ~SystemTray() override;

    void init() override;
    bool accessibilityAvailable() const;
    bool castAvailable() const;
    Q_INVOKABLE void openCast();
    Q_INVOKABLE void registerShellShortcuts(QQuickItem *representation);
    Q_INVOKABLE void startAppearanceMonitoring();
    Q_INVOKABLE void requestAppearanceSync();
    Q_INVOKABLE QRect runDialogArea(QQuickItem *anchor) const;
    Q_INVOKABLE bool runCommand(const QString &command);
    Q_INVOKABLE QRectF panelGlyphBounds(const QString &source);
    Q_INVOKABLE QRectF panelPixmapGlyphBounds(const QVariant &icon) const;
    Q_INVOKABLE void setPanelPopupSlide(QQuickItem *content, int plasmaLocation, int offset);
    Q_INVOKABLE void setNotificationPopupSlide(QQuickItem *content, int offset = 0, bool leftEdge = false);
    // Keep Start/Search independent of the mutually exclusive tray and clock.
    Q_INVOKABLE void prepareShellPopup(const QString &role, QWindow *window);
    Q_INVOKABLE void restoreShellPopupFocus();
    Q_INVOKABLE void dismissAllPopups();
    Q_INVOKABLE bool setSplitPopupBlur(QQuickItem *content, QQuickItem *first, QQuickItem *second,
                                      qreal radius, bool enabled);
    Q_INVOKABLE bool setPopupCardsBlur(QQuickItem *content, const QVariantList &cards,
                                      qreal radius, bool enabled);
    Q_INVOKABLE bool soundsEnabled();
    Q_INVOKABLE bool playNotificationSound(const QString &eventId = QStringLiteral("message-new-instant"),
                                           const QString &appName = QString());

    void restoreContents(KConfigGroup &group) override;

    QAbstractItemModel *sortedSystemTrayModel();

    QAbstractItemModel *configSystemTrayModel();

    Q_INVOKABLE void showPlasmoidMenu(QQuickItem *appletInterface, int x, int y);
    Q_INVOKABLE QPointF popupPosition(QQuickItem *visualParent, int x, int y);
    Q_INVOKABLE bool isSystemTrayApplet(const QString &appletId);
    Q_INVOKABLE QQuickItem *appletForPluginId(const QString &pluginId);
    Q_INVOKABLE void stackItemBefore(QQuickItem *newItem, QQuickItem *beforeItem);
    Q_INVOKABLE void stackItemAfter(QQuickItem *newItem, QQuickItem *afterItem);
    Q_INVOKABLE void activate(const QString &service, QPoint pos, QQuickItem *statusNotifierIcon);
    Q_INVOKABLE void secondaryActivate(const QString &service, QPoint pos);
    Q_INVOKABLE void openContextMenu(const QString &service, QPoint pos, QQuickItem *statusNotifierIcon);
    Q_INVOKABLE void scroll(const QString &service, int delta, const QString &direction);

Q_SIGNALS:
    void castAvailabilityChanged();
    void clipboardHistoryRequested();
    void runDialogRequested();
    void popupBlurPreferencesChanged();

private Q_SLOTS:
    void onEnabledAppletsChanged();
    void startApplet(const QString &pluginId);
    void stopApplet(const QString &pluginId);

private:
    void migrateFromSystrayContainer();
    SystemTrayModel *systemTrayModel();
    void initSettingsAndRegistry();
    void bindShellCapabilities();
    QAction *ensurePopupHost();

    KConfigWatcher::Ptr m_configWatcher;
    QPointer<QAction> m_popupHost;
    QPointer<PanelPopupHost> m_localPopupHost;
    bool m_xwaylandClientsScale = true;

    QPointer<SystemTraySettings> m_settings;
    QPointer<PlasmoidRegistry> m_plasmoidRegistry;

    PlasmoidModel *m_plasmoidModel = nullptr;
    StatusNotifierModel *m_statusNotifierModel = nullptr;
    SystemTrayModel *m_systemTrayModel = nullptr;
    SortedSystemTrayModel *m_sortedSystemTrayModel = nullptr;
    SortedSystemTrayModel *m_configSystemTrayModel = nullptr;

    QHash<QString /*plugin id*/, int /*config group*/> m_configGroupIds;
    QHash<QString, QRectF> m_panelGlyphBounds;
    QMetaObject::Connection m_pendingActivateConnection;
    QMetaObject::Connection m_pendingContextMenuConnection;
};

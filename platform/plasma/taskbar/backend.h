/*
    SPDX-FileCopyrightText: 2013-2016 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <KConfigWatcher>

#include <QObject>
#include <QPointer>
#include <QRect>
#include <QUrl>
#include <QVariant>

#include <netwm.h>
#include <qqmlregistration.h>
#include <qwindowdefs.h>

#include "kactivitymanagerd_plugins_settings.h"

class QAction;
class KActionCollection;
class QActionGroup;
class QQuickItem;
class QQuickWindow;
class QJsonArray;

namespace KActivities
{
class Consumer;
}

class Backend : public QObject
{
    Q_OBJECT
    QML_ELEMENT

public:
    enum MiddleClickAction {
        None = 0,
        Close,
        NewInstance,
        ToggleMinimized,
        ToggleGrouping,
        BringToCurrentDesktop,
    };

    Q_ENUM(MiddleClickAction)

    explicit Backend(QObject *parent = nullptr);
    ~Backend() override;

    // Meta+1..9 and the other task shortcuts (ported from Plasma 6.8,
    // where plasmashell no longer handles them itself).
    Q_PROPERTY(QObject *applet READ applet WRITE setApplet NOTIFY appletChanged)
    Q_PROPERTY(int screen READ screen WRITE setScreen NOTIFY screenChanged)
    Q_PROPERTY(bool hasActiveTask READ hasActiveTask WRITE setHasActiveTask NOTIFY hasActiveTaskChanged)
    Q_PROPERTY(bool showsOnlyCurrentScreen READ showsOnlyCurrentScreen WRITE setShowsOnlyCurrentScreen NOTIFY showsOnlyCurrentScreenChanged)
    Q_PROPERTY(int iconThemeRevision READ iconThemeRevision NOTIFY iconThemeRevisionChanged)

    QObject *applet() const;
    void setApplet(QObject *applet);

    int screen() const;
    void setScreen(int screen);

    bool hasActiveTask() const;
    void setHasActiveTask(bool active);

    bool showsOnlyCurrentScreen() const;
    void setShowsOnlyCurrentScreen(bool shows);

    int iconThemeRevision() const;

    Q_INVOKABLE void requestAppearanceSync();

    Q_INVOKABLE QVariantList jumpListActions(const QUrl &launcherUrl, QObject *parent, bool hideQuitActions = false);
    Q_INVOKABLE QVariantList placesActions(const QUrl &launcherUrl, bool showAllPlaces, QObject *parent);
    Q_INVOKABLE QVariantList recentDocumentActions(const QUrl &launcherUrl, QObject *parent);
    Q_INVOKABLE void setActionGroup(QAction *action) const;
    Q_INVOKABLE void preserveMenuActionIcon(QAction *action) const;

    Q_INVOKABLE QRect globalRect(QQuickItem *item) const;
    Q_INVOKABLE QVariant normalizedPanelIcon(const QVariant &decoration,
                                             const QUrl &launcherUrl = QUrl(),
                                             int revision = 0) const;
    Q_INVOKABLE QVariant nativeMenuIcon(const QString &role) const;
    Q_INVOKABLE bool systemMonitorAvailable() const;
    Q_INVOKABLE void openSystemMonitor() const;

    Q_INVOKABLE bool isApplication(const QUrl &url) const;

    Q_INVOKABLE qint64 parentPid(qint64 pid) const;

    Q_INVOKABLE static QUrl tryDecodeApplicationsUrl(const QUrl &launcherUrl);
    Q_INVOKABLE static QStringList applicationCategories(const QUrl &launcherUrl);

Q_SIGNALS:
    void appletChanged();
    void screenChanged();
    void hasActiveTaskChanged();
    void showsOnlyCurrentScreenChanged();
    void iconThemeRevisionChanged();

    void activateTaskAtIndexRequested(int index);
    void activatePreviousTaskRequested();
    void activateNextTaskRequested();
    void moveActiveTaskBackwardRequested();
    void moveActiveTaskForwardRequested();

    void addLauncher(const QUrl &url) const;

    void showAllPlaces();

private Q_SLOTS:
    void handleRecentDocumentAction() const;

private:
    void attachShellCapabilities();
    bool isDestroyedApplet() const;
    static void setupShortcuts();
    static Backend *findTargetBackend();
    static void dispatchActivateTaskAtIndex(int index);
    static void dispatchActivatePreviousTask();
    static void dispatchActivateNextTask();
    static void dispatchMoveActiveTaskBackward();
    static void dispatchMoveActiveTaskForward();

    static QVector<Backend *> s_instances;

    QPointer<QObject> m_applet;
    int m_screen = -1;
    bool m_hasActiveTask = false;
    bool m_showsOnlyCurrentScreen = false;
    int m_iconThemeRevision = 0;

    QIcon resolveJumpListMenuIcon(const QString &iconName,
                                  const QString &actionText,
                                  const QString &storageId = QString()) const;
    QVariantList systemSettingsActions(QObject *parent) const;

    QActionGroup *m_actionGroup = nullptr;
    KActivities::Consumer *m_activitiesConsumer = nullptr;

    KActivityManagerdPluginsSettings m_activityManagerPluginsSettings;
    KConfigWatcher::Ptr m_activityManagerPluginsSettingsWatcher;
    KConfigWatcher::Ptr m_iconThemeWatcher;
    KConfigWatcher::Ptr m_plasmaThemeWatcher;
    mutable int m_menuDarkRevision = -1;
    mutable bool m_menuDarkMode = false;
};

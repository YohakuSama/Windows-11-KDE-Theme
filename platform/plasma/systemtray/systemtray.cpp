/*
    SPDX-FileCopyrightText: 2015 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include <utility>

#include "debug.h"
#include "systemtray.h"
#include "panelglyph.h"
#include "panelpopuphost.h"
#include "shellappearancemonitor.h"
#include "shellshortcutrouter.h"

#include "plasmoidregistry.h"
#include "sortedsystemtraymodel.h"
#include "statusnotifieritemhost.h"
#include "statusnotifieritemsource.h"
#include "systemtraymodel.h"
#include "systemtraysettings.h"

#include <QAction>
#include <QCursor>
#include <QGuiApplication>
#include <QFileInfo>
#include <QIcon>
#include <QPixmap>
#include <QUrl>
#include <QMenu>
#include <QPointer>
#include <QQueue>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>
#include <QTimer>
#include <QVariant>

#include <Plasma/Applet>
#include <Plasma/Corona>
#include <Plasma/PluginLoader>

#include <KAcceleratorManager>
#include <KAuthorized>
#include <KIconLoader>
#include <QRegularExpression>
#include <KLocalizedString>
#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KNotificationJobUiDelegate>
#include <KPluginMetaData>
#include <KService>
#include <KSycoca>
#include <KActionCollection>
#include <KSharedConfig>
#include <KWindowSystem>

using namespace Qt::StringLiterals;

SystemTray::SystemTray(QObject *parent, const KPluginMetaData &data, const QVariantList &args)
    : Plasma::Containment(parent, data, args)
{
    connect(KSycoca::self(), &KSycoca::databaseChanged, this, &SystemTray::castAvailabilityChanged);
    setHasConfigurationInterface(true);
    setContainmentDisplayHints(Plasma::Types::ContainmentDrawsPlasmoidHeading | Plasma::Types::ContainmentForcesSquarePlasmoids);
}

void SystemTray::prepareShellPopup(const QString &role, QWindow *window)
{
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "prepareShellPopup", Qt::DirectConnection,
                                  Q_ARG(QString, role), Q_ARG(QWindow *, window));
    }
}

void SystemTray::restoreShellPopupFocus()
{
    if (auto *host = ensurePopupHost())
        QMetaObject::invokeMethod(host, "restoreShellPopupFocus", Qt::DirectConnection);
}

void SystemTray::dismissAllPopups()
{
    if (auto *host = ensurePopupHost())
        QMetaObject::invokeMethod(host, "dismissAllPopups", Qt::DirectConnection);
}

void SystemTray::registerShellShortcuts(QQuickItem *representation)
{
    ShellShortcutRouter::attach(corona(), this, representation);
}

QRect SystemTray::runDialogArea(QQuickItem *anchor) const
{
    QScreen *output = nullptr;
    if (anchor && anchor->window() && anchor->window()->screen()) {
        output = anchor->window()->screen();
    }
    if (QScreen *cursorScreen = QGuiApplication::screenAt(QCursor::pos())) {
        if (!output || QCursor::pos() != QPoint(0, 0)) {
            output = cursorScreen;
        }
    }
    if (!output) {
        output = QGuiApplication::primaryScreen();
    }
    if (!output) {
        return QRect();
    }

    QRect area = output->availableGeometry();
    const QRect screenGeo = output->geometry();

    // On Qt 6 Wayland, QScreen::availableGeometry() equals full output->geometry() because
    // Wayland xdg_output does not subtract zwlr_layer_surface_v1 panel exclusive zones.
    // Subtract our own panel's strut along Plasma::Applet::location() and any other visible
    // PanelView docks on the same output so Win+R sits 12 DIP clear of the taskbar.
    if (anchor && anchor->window() && anchor->window()->screen() == output) {
        const QWindow *panelWin = anchor->window();
        switch (location()) {
        case Plasma::Types::BottomEdge: {
            const int h = panelWin->height();
            if (h > 0 && h < screenGeo.height() / 2) {
                area.setBottom(std::min(area.bottom(), screenGeo.bottom() - h));
            }
            break;
        }
        case Plasma::Types::TopEdge: {
            const int h = panelWin->height();
            if (h > 0 && h < screenGeo.height() / 2) {
                area.setTop(std::max(area.top(), screenGeo.top() + h));
            }
            break;
        }
        case Plasma::Types::LeftEdge: {
            const int w = panelWin->width();
            if (w > 0 && w < screenGeo.width() / 2) {
                area.setLeft(std::max(area.left(), screenGeo.left() + w));
            }
            break;
        }
        case Plasma::Types::RightEdge: {
            const int w = panelWin->width();
            if (w > 0 && w < screenGeo.width() / 2) {
                area.setRight(std::min(area.right(), screenGeo.right() - w));
            }
            break;
        }
        default:
            break;
        }
    }

    for (const QWindow *win : QGuiApplication::topLevelWindows()) {
        if (!win || !win->isVisible() || win->screen() != output) {
            continue;
        }
        if (anchor && win == anchor->window()) {
            continue;
        }
        if (!win->inherits("PanelView") && !win->inherits("PlasmaQuick::ContainmentView")) {
            continue;
        }
        const QRect wg = win->geometry();
        if (!wg.isValid() || wg == screenGeo) {
            continue;
        }
        if (wg.width() >= screenGeo.width() * 3 / 4 && wg.height() > 0 && wg.height() < screenGeo.height() / 3) {
            if (std::abs(wg.bottom() - screenGeo.bottom()) <= 4) {
                area.setBottom(std::min(area.bottom(), screenGeo.bottom() - wg.height()));
            } else if (std::abs(wg.top() - screenGeo.top()) <= 4 && wg.top() > 0) {
                area.setTop(std::max(area.top(), screenGeo.top() + wg.height()));
            }
        } else if (wg.height() >= screenGeo.height() * 3 / 4 && wg.width() > 0 && wg.width() < screenGeo.width() / 3) {
            if (std::abs(wg.right() - screenGeo.right()) <= 4) {
                area.setRight(std::min(area.right(), screenGeo.right() - wg.width()));
            } else if (std::abs(wg.left() - screenGeo.left()) <= 4 && wg.left() > 0) {
                area.setLeft(std::max(area.left(), screenGeo.left() + wg.width()));
            }
        }
    }

    return area;
}

bool SystemTray::runCommand(const QString &command)
{
    const QString value = command.trimmed();
    // Match KRunner's shell runner authorization checks.
    if (value.isEmpty() || !KAuthorized::authorize(QStringLiteral("run_command"))
        || !KAuthorized::authorize(KAuthorized::SHELL_ACCESS)) {
        return false;
    }
    auto *job = new KIO::CommandLauncherJob(value, this);
    job->setUiDelegate(new KNotificationJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled));
    job->start();
    return true;
}

bool SystemTray::accessibilityAvailable() const
{
    return KPluginMetaData::findPluginById(u"plasma/kcms/systemsettings"_s, u"kcm_access"_s).isValid();
}

bool SystemTray::castAvailable() const
{
    return bool(KService::serviceByDesktopName(u"org.gnome.NetworkDisplays"_s));
}

void SystemTray::openCast()
{
    const auto service = KService::serviceByDesktopName(u"org.gnome.NetworkDisplays"_s);
    if (!service) {
        return;
    }
    auto *job = new KIO::ApplicationLauncherJob(service);
    job->setUiDelegate(new KNotificationJobUiDelegate(KJobUiDelegate::AutoErrorHandlingEnabled));
    job->start();
}

QRectF SystemTray::panelGlyphBounds(const QString &source)
{
    const QRectF full(0, 0, 1, 1);
    const QUrl url(source);
    QString path = url.isLocalFile() ? url.toLocalFile() : source;
    // Resolve legitimate theme names as well as direct Windows theme paths.
    // Never fetch a URL or decode an arbitrary remote resource.
    static const QRegularExpression iconName(QStringLiteral("^[A-Za-z0-9_.-]+$"));
    if (!path.startsWith(QLatin1Char('/')) && iconName.match(path).hasMatch())
        path = KIconLoader::global()->iconPath(path, -16, true);
    if (!path.startsWith(QLatin1Char('/')) ||
        (!path.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive) &&
         !path.endsWith(QStringLiteral(".svgz"), Qt::CaseInsensitive)))
        return full;
    const auto cached = m_panelGlyphBounds.constFind(path);
    if (cached != m_panelGlyphBounds.constEnd()) return cached.value();
    const QFileInfo file(path);
    if (!file.isFile() || file.size() > 2 * 1024 * 1024) return full;
    const QRectF bounds = WindowsTray::panelGlyphFileBounds(path);
    // The set of tray roles is small. Bound the cache even for changing
    // icon files; source changes recalculate, frames and DPI changes do not.
    if (m_panelGlyphBounds.size() >= 128) m_panelGlyphBounds.clear();
    m_panelGlyphBounds.insert(path, bounds);
    return bounds;
}

QRectF SystemTray::panelPixmapGlyphBounds(const QVariant &value) const
{
    // Fcitx publishes small text pixmaps. Reuse the existing optical bounds
    // calculation when its icon changes rather than scaling the whole tray.
    const QIcon icon = value.value<QIcon>();
    if (icon.isNull()) return QRectF(0, 0, 1, 1);
    return WindowsTray::panelGlyphBounds(icon.pixmap(QSize(48, 48)).toImage());
}

void SystemTray::setPanelPopupSlide(QQuickItem *content, int plasmaLocation, int offset)
{
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "setPanelPopupSlide", Qt::DirectConnection,
                                  Q_ARG(QQuickItem *, content),
                                  Q_ARG(int, plasmaLocation),
                                  Q_ARG(int, offset));
    }
}

void SystemTray::setNotificationPopupSlide(QQuickItem *content, int offset, bool leftEdge)
{
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "setNotificationPopupSlide", Qt::DirectConnection,
                                  Q_ARG(QQuickItem *, content),
                                  Q_ARG(int, offset),
                                  Q_ARG(bool, leftEdge));
    }
}

bool SystemTray::setSplitPopupBlur(QQuickItem *content, QQuickItem *first, QQuickItem *second,
                                   qreal radius, bool enabled)
{
    bool applied = false;
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "setSplitPopupBlur", Qt::DirectConnection,
                                  Q_RETURN_ARG(bool, applied),
                                  Q_ARG(QQuickItem *, content),
                                  Q_ARG(QQuickItem *, first),
                                  Q_ARG(QQuickItem *, second),
                                  Q_ARG(qreal, radius),
                                  Q_ARG(bool, enabled));
    }
    return applied;
}

bool SystemTray::setPopupCardsBlur(QQuickItem *content, const QVariantList &cards,
                                   qreal radius, bool enabled)
{
    bool applied = false;
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "setPopupCardsBlur", Qt::DirectConnection,
                                  Q_RETURN_ARG(bool, applied),
                                  Q_ARG(QQuickItem *, content),
                                  Q_ARG(QVariantList, cards),
                                  Q_ARG(qreal, radius),
                                  Q_ARG(bool, enabled));
    }
    return applied;
}

bool SystemTray::soundsEnabled()
{
    bool enabled = true;
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "soundsEnabled", Qt::DirectConnection,
                                  Q_RETURN_ARG(bool, enabled));
    }
    return enabled;
}

bool SystemTray::playNotificationSound(const QString &eventId, const QString &appName)
{
    bool played = false;
    if (auto *host = ensurePopupHost()) {
        QMetaObject::invokeMethod(host, "playNotificationSound", Qt::DirectConnection,
                                  Q_RETURN_ARG(bool, played),
                                  Q_ARG(QString, eventId),
                                  Q_ARG(QString, appName));
    }
    return played;
}

SystemTray::~SystemTray()
{
    ShellShortcutRouter::detach(corona(), this);
    delete m_settings;
}

void SystemTray::init()
{
    migrateFromSystrayContainer();

    Containment::init();

    initSettingsAndRegistry();

    connect(this, &Containment::appletAdded, this, [this](Plasma::Applet *applet) {
        disconnect(applet, &Applet::activated, this, &Applet::activated);
    });

    auto config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::NoGlobals);
    if (KWindowSystem::isPlatformWayland()) {
        KConfigGroup kscreenGroup = config->group(QStringLiteral("KScreen"));
        m_xwaylandClientsScale = kscreenGroup.readEntry("XwaylandClientsScale", true);
    }

    m_configWatcher = KConfigWatcher::create(config);
    connect(m_configWatcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &names) {
        if (KWindowSystem::isPlatformWayland() && group.name() == u"KScreen" && names.contains(QByteArrayLiteral("XwaylandClientsScale"))) {
            m_xwaylandClientsScale = group.readEntry("XwaylandClientsScale", true);
        }
    });

    connect(this, &Plasma::Applet::containmentChanged, this, &SystemTray::bindShellCapabilities);
    connect(this, &Plasma::Applet::destroyedChanged, this, [this](bool) {
        ShellShortcutRouter::refresh(corona());
    });
    bindShellCapabilities();
}

void SystemTray::bindShellCapabilities()
{
    if (auto *shell = corona()) {
        PanelPopupHost::installForShell(shell);
        ShellAppearanceMonitor::ensureForShell(shell);
        ShellShortcutRouter::ensureForShell(shell);
    }
    ensurePopupHost();
}

QAction *SystemTray::ensurePopupHost()
{
    QAction *host = PanelPopupHost::ensureForPanel(PanelPopupHost::panelForApplet(this));
    if (!host) {
        if (!m_localPopupHost)
            m_localPopupHost = new PanelPopupHost(this);
        host = m_localPopupHost.data();
    }
    if (m_popupHost.data() != host) {
        if (m_popupHost)
            disconnect(m_popupHost.data(), nullptr, this, nullptr);
        m_popupHost = host;
        connect(host, SIGNAL(popupBlurPreferencesChanged()),
                this, SIGNAL(popupBlurPreferencesChanged()), Qt::UniqueConnection);
    }
    return host;
}

void SystemTray::startAppearanceMonitoring()
{
    ShellAppearanceMonitor::startForShell(corona());
}

void SystemTray::requestAppearanceSync()
{
    ShellAppearanceMonitor::requestSyncForShell(corona());
}

void SystemTray::initSettingsAndRegistry()
{
    if (!m_settings) {
        m_settings = new SystemTraySettings(configScheme(), this);
        connect(m_settings, &SystemTraySettings::enabledPluginsChanged, this, &SystemTray::onEnabledAppletsChanged);
    }

    if (!m_plasmoidRegistry) {
        m_plasmoidRegistry = new PlasmoidRegistry(m_settings, this);
        connect(m_plasmoidRegistry, &PlasmoidRegistry::plasmoidEnabled, this, &SystemTray::startApplet);
        connect(m_plasmoidRegistry, &PlasmoidRegistry::plasmoidStopped, this, &SystemTray::stopApplet);
    }
}

void SystemTray::migrateFromSystrayContainer()
{
    KConfigGroup rootCg(corona()->config(), QStringLiteral("Containments"));
    KConfigGroup ownCg = KConfigGroup(config());
    KConfigGroup oldAppletCg(&ownCg, QStringLiteral("Configuration"));
    const uint oldSystrayId = oldAppletCg.readEntry(QStringLiteral("SystrayContainmentId"), 0);

    if (oldSystrayId == 0) {
        return;
    }

    KConfigGroup oldContCg = KConfigGroup(&rootCg, QString::number(oldSystrayId));

    QQueue<QPair<KConfigGroup, KConfigGroup>> queue;
    queue.enqueue(qMakePair(oldContCg, ownCg));
    while (!queue.isEmpty()) {
        QPair<KConfigGroup, KConfigGroup> current = queue.dequeue();
        const KConfigGroup &currentSource = current.first;
        KConfigGroup &currentDest = current.second;

        const QMap<QString, QString> entries = currentSource.entryMap();
        for (auto it = entries.constBegin(); it != entries.constEnd(); ++it) {
            currentDest.writeEntry(it.key(), currentSource.readEntry(it.key(), QString()));
        }

        const QStringList groups = currentSource.groupList();
        for (const QString &group : groups) {
            KConfigGroup sourceSubGroup = currentSource.group(group);
            KConfigGroup destSubGroup = currentDest.group(group);
            queue.enqueue(qMakePair(sourceSubGroup, destSubGroup));
        }
    }

    for (Plasma::Containment *cont : corona()->containments()) {
        if (cont->id() == oldSystrayId) {
            delete cont;
            break;
        }
    }
    rootCg.deleteGroup(QString::number(oldSystrayId));

    oldAppletCg.deleteEntry(QStringLiteral("SystrayContainmentId"));

    for (Applet *a : applets()) {
        a->configChanged();
    }
}

void SystemTray::restoreContents(KConfigGroup &group)
{
    if (!isContainment()) {
        qCWarning(SYSTEM_TRAY) << "Loaded as an applet, this shouldn't have happened";
        return;
    }

    KConfigGroup shortcutConfig(&group, u"Shortcuts"_s);
    QString shortcutText = shortcutConfig.readEntryUntranslated("global", QString());
    if (!shortcutText.isEmpty()) {
        setGlobalShortcut(QKeySequence(shortcutText));
    }

    KConfigGroup cg = group.group(u"Applets"_s);
    for (const QString &group : cg.groupList()) {
        KConfigGroup appletConfig(&cg, group);
        QString plugin = appletConfig.readEntry("plugin");
        if (!plugin.isEmpty()) {
            m_configGroupIds[plugin] = group.toInt();
        }
    }

    initSettingsAndRegistry();
    m_plasmoidRegistry->init();
}

void SystemTray::showPlasmoidMenu(QQuickItem *appletInterface, int x, int y)
{
    if (!appletInterface) {
        return;
    }

    auto *applet = appletInterface->property("_plasma_applet").value<Plasma::Applet *>();
    if (!applet) {
        return;
    }

    QPointF pos = appletInterface->mapToScene(QPointF(x, y));

    if (appletInterface->window() && appletInterface->window()->screen()) {
        pos = appletInterface->window()->mapToGlobal(pos.toPoint());
    } else {
        pos = QPoint();
    }

    auto *desktopMenu = new QMenu;
    desktopMenu->setProperty("wmDesktopMenuPanel", true);
    desktopMenu->setAttribute(Qt::WA_TranslucentBackground);
    connect(this, &QObject::destroyed, desktopMenu, &QMenu::close);
    desktopMenu->setAttribute(Qt::WA_DeleteOnClose);

    auto ungrabMouseHack = [appletInterface]() {
        if (appletInterface->window() && appletInterface->window()->mouseGrabberItem()) {
            appletInterface->window()->mouseGrabberItem()->ungrabMouse();
        }
    };

    QTimer::singleShot(0, appletInterface, ungrabMouseHack);

    Q_EMIT applet->contextualActionsAboutToShow();
    const auto contextActions = applet->contextualActions();
    for (QAction *action : contextActions) {
        if (action) {
            desktopMenu->addAction(action);
        }
    }

    if (applet->internalAction(QStringLiteral("configure"))) {
        desktopMenu->addAction(applet->internalAction(QStringLiteral("configure")));
    }

    if (desktopMenu->isEmpty()) {
        delete desktopMenu;
        return;
    }

    KAcceleratorManager::manage(desktopMenu);

    desktopMenu->setProperty("wmDesktopMenuPanel", true);
    desktopMenu->winId();
    desktopMenu->windowHandle()->setTransientParent(appletInterface->window());
    desktopMenu->popup(pos.toPoint());
}

QPointF SystemTray::popupPosition(QQuickItem *visualParent, int x, int y)
{
    if (!visualParent) {
        return {0, 0};
    }

    QPointF pos = visualParent->mapToScene(QPointF(x, y));

    QQuickWindow *const window = visualParent->window();
    if (window && window->screen()) {
        pos = window->mapToGlobal(pos.toPoint());
    }

    return pos;
}

bool SystemTray::isSystemTrayApplet(const QString &appletId)
{
    if (m_plasmoidRegistry) {
        return m_plasmoidRegistry->isSystemTrayApplet(appletId);
    }
    return false;
}

QQuickItem *SystemTray::appletForPluginId(const QString &pluginId)
{
    if (!m_plasmoidModel || pluginId.isEmpty()) {
        return nullptr;
    }
    const auto roles = m_plasmoidModel->roleNames();
    int itemIdRole = -1, appletRole = -1;
    for (auto it = roles.constBegin(); it != roles.constEnd(); ++it) {
        if (it.value() == QByteArrayLiteral("itemId")) {
            itemIdRole = it.key();
        } else if (it.value() == QByteArrayLiteral("applet")) {
            appletRole = it.key();
        }
    }
    if (itemIdRole < 0 || appletRole < 0) {
        return nullptr;
    }
    for (int i = 0; i < m_plasmoidModel->rowCount(); ++i) {
        const QModelIndex idx = m_plasmoidModel->index(i, 0);
        if (m_plasmoidModel->data(idx, itemIdRole).toString() == pluginId) {
            return m_plasmoidModel->data(idx, appletRole).value<QQuickItem *>();
        }
    }
    return nullptr;
}

SystemTrayModel *SystemTray::systemTrayModel()
{
    if (!m_systemTrayModel) {
        m_systemTrayModel = new SystemTrayModel(this);

        m_plasmoidModel = new PlasmoidModel(m_settings, m_plasmoidRegistry, m_systemTrayModel);
        connect(this, &SystemTray::appletAdded, m_plasmoidModel, &PlasmoidModel::addApplet);
        connect(this, &SystemTray::appletRemoved, m_plasmoidModel, &PlasmoidModel::removeApplet);
        for (auto applet : applets()) {
            m_plasmoidModel->addApplet(applet);
        }

        m_statusNotifierModel = new StatusNotifierModel(m_settings, m_systemTrayModel);

        m_systemTrayModel->addSourceModel(m_plasmoidModel);
        m_systemTrayModel->addSourceModel(m_statusNotifierModel);
        m_systemTrayModel->addSourceModel(new BackgroundAppsFilteredModel(new BackgroundAppsModel(m_settings, m_systemTrayModel), m_systemTrayModel));
    }

    return m_systemTrayModel;
}

QAbstractItemModel *SystemTray::sortedSystemTrayModel()
{
    if (!m_sortedSystemTrayModel) {
        m_sortedSystemTrayModel = new SortedSystemTrayModel(SortedSystemTrayModel::SortingType::SystemTray, this);
        m_sortedSystemTrayModel->setSourceModel(systemTrayModel());
    }
    return m_sortedSystemTrayModel;
}

QAbstractItemModel *SystemTray::configSystemTrayModel()
{
    if (!m_configSystemTrayModel) {
        m_configSystemTrayModel = new SortedSystemTrayModel(SortedSystemTrayModel::SortingType::ConfigurationPage, this);
        m_configSystemTrayModel->setSourceModel(systemTrayModel());
    }
    return m_configSystemTrayModel;
}

void SystemTray::onEnabledAppletsChanged()
{
    const auto appletsList = applets();
    for (Plasma::Applet *applet : appletsList) {
        if (!applet->pluginMetaData().isValid()) {
            applet->config().parent().deleteGroup();
            delete applet;
        } else {
            const QString task = applet->pluginMetaData().pluginId();
            if (!m_settings->isEnabledPlugin(task)) {
                applet->config().parent().deleteGroup();
                delete applet;
                m_configGroupIds.remove(task);
            }
        }
    }
}

void SystemTray::startApplet(const QString &pluginId)
{
    const auto appletsList = applets();
    for (Plasma::Applet *applet : appletsList) {
        if (!applet->pluginMetaData().isValid()) {
            continue;
        }

        if (pluginId == applet->pluginMetaData().pluginId()) {
            if (!applet->destroyed()) {
                return;
            }
        }
    }

    qCDebug(SYSTEM_TRAY) << "Adding applet:" << pluginId;

    if (m_configGroupIds.contains(pluginId)) {
        auto applet = Plasma::PluginLoader::self()->loadApplet(pluginId, m_configGroupIds.value(pluginId), QVariantList());
        if (!applet) {
            qCWarning(SYSTEM_TRAY) << "Unable to find applet" << pluginId;
            return;
        }
        applet->setProperty("org.kde.plasma:force-create", true);
        addApplet(std::move(applet));
    } else {
        Applet *applet = createApplet(pluginId, QVariantList() << u"org.kde.plasma:force-create"_s);
        if (applet) {
            m_configGroupIds[pluginId] = applet->id();
        }
    }
}

void SystemTray::stopApplet(const QString &pluginId)
{
    const auto appletsList = applets();
    for (Plasma::Applet *applet : appletsList) {
        if (applet->pluginMetaData().isValid() && pluginId == applet->pluginMetaData().pluginId()) {
            delete applet;
        }
    }
}

void SystemTray::stackItemBefore(QQuickItem *newItem, QQuickItem *beforeItem)
{
    if (!newItem || !beforeItem) {
        return;
    }
    newItem->stackBefore(beforeItem);
}

void SystemTray::stackItemAfter(QQuickItem *newItem, QQuickItem *afterItem)
{
    if (!newItem || !afterItem) {
        return;
    }
    newItem->stackAfter(afterItem);
}

void SystemTray::activate(const QString &service, QPoint pos, QQuickItem *statusNotifierIcon)
{
    const auto source = StatusNotifierItemHost::self()->itemForService(service);

    if (!source) {
        qCWarning(SYSTEM_TRAY) << "activate: Could not find item for service" << service;
        return;
    }

    // activate() is a D-Bus round trip; the tray delegate can be destroyed
    // (layout change, item hidden) before the reply arrives. Guard it and
    // replace any prior in-flight connection so rapid clicks never stack.
    disconnect(m_pendingActivateConnection);
    QPointer<QQuickItem> iconGuard(statusNotifierIcon);
    m_pendingActivateConnection = connect(
        source,
        &StatusNotifierItemSource::activateResult,
        this,
        [this, service, pos, iconGuard](bool res) {
            if (!res) {
                openContextMenu(service, pos, iconGuard.data());
            }
        },
        Qt::SingleShotConnection);

    source->activate(pos.x(), pos.y());
}

void SystemTray::secondaryActivate(const QString &service, QPoint pos)
{
    const auto source = StatusNotifierItemHost::self()->itemForService(service);

    if (!source) {
        qCWarning(SYSTEM_TRAY) << "secondaryActivate: Could not find item for service" << service;
        return;
    }

    source->secondaryActivate(pos.x(), pos.y());
}

void SystemTray::openContextMenu(const QString &service, QPoint pos, QQuickItem *statusNotifierIcon)
{
    const auto source = StatusNotifierItemHost::self()->itemForService(service);

    if (!source) {
        qCWarning(SYSTEM_TRAY) << "openContextMenu: Could not find item for service" << service;
        return;
    }

    disconnect(m_pendingContextMenuConnection);
    QPointer<QQuickItem> iconGuard(statusNotifierIcon);
    m_pendingContextMenuConnection = connect(
        source,
        &StatusNotifierItemSource::contextMenuReady,
        this,
        [this, iconGuard, pos](QMenu *menu) {
            if (menu && !menu->isEmpty()) {
                KAcceleratorManager::manage(menu);

                // The icon may have been destroyed while the menu was fetched
                // over D-Bus; still show the menu, just without a parent.
                QQuickWindow *iconWindow = iconGuard ? iconGuard->window() : nullptr;
                if (iconWindow) {
                    menu->setProperty("wmDesktopMenuPanel", true);
                }
                menu->winId();
                if (iconWindow) {
                    menu->windowHandle()->setTransientParent(iconWindow);
                }
                menu->popup(pos);

                if (iconWindow) {
                    if (auto item = iconWindow->mouseGrabberItem()) {
                        item->ungrabMouse();
                    }
                }
            }
        },
        Qt::SingleShotConnection);

    source->contextMenu(pos.x(), pos.y());
}

void SystemTray::scroll(const QString &service, int delta, const QString &direction)
{
    const auto source = StatusNotifierItemHost::self()->itemForService(service);

    if (!source) {
        qCWarning(SYSTEM_TRAY) << "scroll: Could not find item for service" << service;
        return;
    }

    source->scroll(delta, direction);
}

K_PLUGIN_CLASS_WITH_JSON(SystemTray, "metadata.json")

#include "systemtray.moc"

#include "moc_systemtray.cpp"

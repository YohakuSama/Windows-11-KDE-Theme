/*
    SPDX-FileCopyrightText: 2012-2016 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "backend.h"

#include "log_settings.h"
#include "panelpopuphost.h"
#include "shellappearancemonitor.h"
#include "shellshortcutrouter.h"

#include <Plasma/Applet>
#include <Plasma/Containment>
#include <Plasma/Corona>
#include <KActionCollection>
#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>
#include <KGlobalAccel>
#include <KDesktopFile>
#include <KFileItem>
#include <KFilePlacesModel>
#include <KLocalizedString>
#include <KNotificationJobUiDelegate>
#include <KProtocolInfo>
#include <KService>
#include <KServiceAction>
#include <KWindowEffects>
#include <KWindowSystem>

#include <KApplicationTrader>
#include <KIO/ApplicationLauncherJob>

#include <QAction>
#include <QActionGroup>
#include <QApplication>
#include <QJsonArray>
#include <QIcon>
#include <QImage>
#include <QImageReader>
#include <QFile>
#include <QFileInfo>
#include <QDateTime>
#include <QHash>
#include <QPainter>
#include <QPalette>
#include <QPixmapCache>
#include <QRegularExpression>
#include <QPixmap>
#include "panelicon.h"
#include <QMenu>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>
#include <QStandardPaths>
#include <QTimer>
#include <QVersionNumber>

#include <mutex>

#include <PlasmaActivities/Consumer>
#include <PlasmaActivities/Stats/Cleaning>
#include <PlasmaActivities/Stats/ResultSet>
#include <PlasmaActivities/Stats/Terms>

#include <processcore/process.h>
#include <processcore/processes.h>

namespace KAStats = KActivities::Stats;

using namespace KAStats;
using namespace KAStats::Terms;

static constexpr int NoApplications = 2; // kactivitymanager StatsPlugin WhatToRemember.

QVector<Backend *> Backend::s_instances;

Backend::Backend(QObject *parent)
    : QObject(parent)
    , m_actionGroup(new QActionGroup(this))
    , m_activityManagerPluginsSettingsWatcher(KConfigWatcher::create(m_activityManagerPluginsSettings.sharedConfig()))
{
    connect(m_activityManagerPluginsSettingsWatcher.get(),
            &KConfigWatcher::configChanged,
            this,
            [this](const KConfigGroup &group, const QByteArrayList &names) {
                if (group.name() == QLatin1String("Plugin-org.kde.ActivityManager.Resources.Scoring")
                    && names.contains(QByteArrayLiteral("what-to-remember"))) {
                    m_activityManagerPluginsSettings.load();
                }
            });

    auto globals = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
    if (const QString initialTheme = KConfigGroup(globals, QStringLiteral("Icons")).readEntry(QStringLiteral("Theme"), QString());
        !initialTheme.isEmpty() && QIcon::themeName() != initialTheme) {
        QIcon::setThemeName(initialTheme);
    }
    auto bumpThemeRevision = [this]() {
        QPixmapCache::clear();
        ++m_iconThemeRevision;
        Q_EMIT iconThemeRevisionChanged();
    };
    m_iconThemeWatcher = KConfigWatcher::create(globals);
    connect(m_iconThemeWatcher.data(),
            &KConfigWatcher::configChanged,
            this,
            [this, bumpThemeRevision](const KConfigGroup &group, const QByteArrayList &) {
                if (group.name() == QLatin1String("Icons") || group.name() == QLatin1String("General")) {
                    auto cfg = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
                    cfg->reparseConfiguration();
                    const QString theme = KConfigGroup(cfg, QStringLiteral("Icons")).readEntry(QStringLiteral("Theme"), QString());
                    if (!theme.isEmpty() && QIcon::themeName() != theme) {
                        QIcon::setThemeName(theme);
                    }
                    bumpThemeRevision();
                }
            });
    auto plasmaCfg = KSharedConfig::openConfig(QStringLiteral("plasmarc"), KConfig::CascadeConfig);
    m_plasmaThemeWatcher = KConfigWatcher::create(plasmaCfg);
    connect(m_plasmaThemeWatcher.data(),
            &KConfigWatcher::configChanged,
            this,
            [bumpThemeRevision](const KConfigGroup &group, const QByteArrayList &) {
                if (group.name() == QLatin1String("Theme")) {
                    bumpThemeRevision();
                }
            });

    s_instances.append(this);
    setupShortcuts();
}

int Backend::iconThemeRevision() const
{
    return m_iconThemeRevision;
}

QVariant Backend::normalizedPanelIcon(const QVariant &decoration,
                                      const QUrl &launcherUrl,
                                      int revision) const
{
    QIcon original;
    QString cacheIdentity;
    const QString activeTheme = QIcon::themeName();
    const auto hasWindowsModernAppIcon = [&activeTheme, revision](const QString &iconName) -> bool {
        if (iconName.isEmpty() || iconName.contains(QLatin1Char('/'))) {
            return false;
        }
        static int cachedRev = -1;
        static QHash<QString, bool> appIconCache;
        if (cachedRev != revision) {
            appIconCache.clear();
            cachedRev = revision;
        }
        const QString k = activeTheme + QLatin1Char(':') + iconName;
        if (const auto it = appIconCache.constFind(k); it != appIconCache.constEnd()) {
            return it.value();
        }
        QStringList themes;
        if (activeTheme.startsWith(QLatin1String("windows-modern"))) {
            themes.append(activeTheme);
        }
        themes.append(QStringLiteral("windows-modern-light"));
        themes.append(QStringLiteral("windows-modern"));
        themes.removeDuplicates();
        bool found = false;
        for (const QString &theme : std::as_const(themes)) {
            for (const QString &ext : {QStringLiteral(".svg"), QStringLiteral(".png")}) {
                const QString rel = QStringLiteral("icons/") + theme + QStringLiteral("/apps/") + iconName + ext;
                if (!QStandardPaths::locate(QStandardPaths::GenericDataLocation, rel).isEmpty()) {
                    found = true;
                    break;
                }
            }
            if (found) break;
        }
        if (appIconCache.size() >= 256) {
            appIconCache.clear();
        }
        appIconCache.insert(k, found);
        return found;
    };

    if (!launcherUrl.isEmpty()) {
        const QUrl desktopUrl = tryDecodeApplicationsUrl(launcherUrl);
        if (desktopUrl.isLocalFile() && KDesktopFile::isDesktopFile(desktopUrl.toLocalFile())) {
            const QString desktopId = QFileInfo(desktopUrl.toLocalFile()).completeBaseName();
            QString desktopIcon = KDesktopFile(desktopUrl.toLocalFile()).readIcon().trimmed();
            if (desktopId == QLatin1String("systemsettings")
                || desktopId == QLatin1String("org.kde.systemsettings")
                || desktopId == QLatin1String("kdesystemsettings")) {
                desktopIcon = QStringLiteral("org.kde.systemsettings");
            }
            if (hasWindowsModernAppIcon(desktopIcon)) {
                original = QIcon::fromTheme(desktopIcon);
                cacheIdentity = QStringLiteral("desktop:") + desktopIcon;
            }
        }
    }

    if (original.isNull()) {
        if (decoration.canConvert<QIcon>()) {
            original = decoration.value<QIcon>();
            if (!original.name().isEmpty()) {
                cacheIdentity = QStringLiteral("name:") + original.name();
                original = QIcon::fromTheme(original.name());
            }
        } else if (decoration.metaType().id() == QMetaType::QString) {
            const QString iconName = decoration.toString();
            cacheIdentity = QStringLiteral("str:") + iconName;
            original = QIcon::fromTheme(iconName);
        }
    }
    if (original.isNull()) {
        return decoration;
    }
    static QHash<QString, QIcon> normalizedCache;
    QString fullKey;
    if (!cacheIdentity.isEmpty()) {
        fullKey = activeTheme + QLatin1Char(':') + QString::number(revision) + QLatin1Char(':') + cacheIdentity;
        const auto cached = normalizedCache.constFind(fullKey);
        if (cached != normalizedCache.constEnd()) {
            return QVariant::fromValue(cached.value());
        }
    }
    const QImage canvas = WindowsModern::normalizedPanelImage(original.pixmap(QSize(96, 96), 1.0).toImage());
    if (canvas.isNull()) {
        return QVariant::fromValue(original);
    }
    const QIcon normalized(QPixmap::fromImage(canvas));
    if (!fullKey.isEmpty()) {
        if (normalizedCache.size() >= 256) {
            normalizedCache.clear();
        }
        normalizedCache.insert(fullKey, normalized);
    }
    return QVariant::fromValue(normalized);
}

static QVector<qreal> activeMenuDprs()
{
    QVector<qreal> dprs;
    dprs.reserve(4);
    for (const QScreen *screen : QGuiApplication::screens()) {
        if (!screen) continue;
        const qreal d = screen->devicePixelRatio();
        if (d > 0.0 && !dprs.contains(d)) {
            dprs.append(d);
        }
    }
    if (!dprs.contains(1.0)) {
        dprs.append(1.0);
    }
    return dprs;
}

// Use the same private importer as the desktop context menu. A QIcon
// returned to PlasmaExtras is already tinted; no inherited theme lookup
// can replace a missing Windows role with a KDE icon.
QVariant Backend::nativeMenuIcon(const QString &role) const
{
    static const QRegularExpression validRole(
        QStringLiteral("^(actions|status|devices|apps|categories|places|emblems)/[A-Za-z0-9_.+-]+$"));
    if (!validRole.match(role).hasMatch())
        return QVariant::fromValue(QIcon());

    const QPalette palette = QApplication::palette("QMenu");
    if (m_menuDarkRevision != m_iconThemeRevision) {
        const auto plasmaConfig = KSharedConfig::openConfig(QStringLiteral("plasmarc"), KConfig::CascadeConfig);
        const QString plasmaTheme = KConfigGroup(plasmaConfig, QStringLiteral("Theme")).readEntry("name", QString());
        const auto globalConfig = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
        const QString scheme = KConfigGroup(globalConfig, QStringLiteral("General")).readEntry("ColorScheme", QString());
        bool dark = palette.color(QPalette::Active, QPalette::Window).lightness() < 128;
        if (plasmaTheme == QLatin1String("Windows-modern-light"))
            dark = false;
        else if (plasmaTheme == QLatin1String("Windows-modern-dark"))
            dark = true;
        else if (scheme == QLatin1String("WindowsModernLight"))
            dark = false;
        else if (scheme == QLatin1String("WindowsModernDark"))
            dark = true;
        m_menuDarkMode = dark;
        m_menuDarkRevision = m_iconThemeRevision;
    }

    const QColor foreground(m_menuDarkMode ? QStringLiteral("#FFFFFF") : QStringLiteral("#1E1E1E"));
    const QColor selected = palette.color(QPalette::Active, QPalette::HighlightedText);
    const QString key = role + QLatin1Char(':') + QString::number(m_iconThemeRevision)
        + QLatin1Char(':') + (m_menuDarkMode ? QLatin1Char('d') : QLatin1Char('l'))
        + QLatin1Char(':') + selected.name(QColor::HexArgb);
    static QHash<QString, QIcon> iconCache;
    if (const auto cached = iconCache.constFind(key); cached != iconCache.constEnd())
        return QVariant::fromValue(cached.value());

    // Cache validated vector-SVG filesystem lookups per (role, revision) so missing
    // context probes never re-stat or re-read 64 KB from disk.
    static int pathCacheRev = -1;
    static QHash<QString, QString> pathCache;
    if (pathCacheRev != m_iconThemeRevision) {
        pathCache.clear();
        iconCache.clear();
        pathCacheRev = m_iconThemeRevision;
    }
    QString path;
    if (const auto pit = pathCache.constFind(role); pit != pathCache.constEnd()) {
        path = pit.value();
    } else {
        const QString located = QStandardPaths::locate(QStandardPaths::GenericDataLocation,
            QStringLiteral("windows-modern/native-assets/icons/") + role + QStringLiteral(".svg"));
        const QFileInfo info(located);
        if (info.isFile() && !info.isSymLink()) {
            QFile svgFile(located);
            if (svgFile.open(QIODevice::ReadOnly)) {
                const QByteArray svgHead = svgFile.read(64 * 1024);
                if (!svgHead.isEmpty() && svgHead.contains("<path") && !svgHead.contains("<image")) {
                    path = located;
                }
            }
        }
        if (pathCache.size() >= 512)
            pathCache.clear();
        pathCache.insert(role, path);
    }
    if (path.isEmpty())
        return QVariant::fromValue(QIcon());

    QColor disabled = foreground;
    disabled.setAlpha(96);
    QIcon icon;
    for (const qreal dpr : activeMenuDprs()) {
        const int size = qRound(16 * dpr);
        QImageReader reader(path);
        reader.setScaledSize(QSize(size, size));
        const QImage mask = reader.read().convertToFormat(QImage::Format_ARGB32_Premultiplied);
        if (mask.isNull())
            continue;
        const auto add = [&](const QColor &color, QIcon::Mode mode) {
            QImage image = mask;
            QPainter painter(&image);
            painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
            painter.fillRect(image.rect(), color);
            painter.end();
            QPixmap pixmap = QPixmap::fromImage(image);
            pixmap.setDevicePixelRatio(dpr);
            icon.addPixmap(pixmap, mode);
        };
        add(foreground, QIcon::Normal);
        add(disabled, QIcon::Disabled);
        add(selected, QIcon::Selected);
    }
    if (!icon.isNull()) {
        if (iconCache.size() >= 256)
            iconCache.clear();
        iconCache.insert(key, icon);
    }
    return QVariant::fromValue(icon);
}

static KService::Ptr resolveSystemMonitorService()
{
    for (const auto &desktopName : {
             QStringLiteral("org.kde.plasma-systemmonitor"),
             QStringLiteral("plasma-systemmonitor"),
             QStringLiteral("org.kde.ksysguard"),
         }) {
        if (const KService::Ptr service = KService::serviceByDesktopName(desktopName)) {
            return service;
        }
    }
    return {};
}

bool Backend::systemMonitorAvailable() const
{
    return static_cast<bool>(resolveSystemMonitorService());
}

void Backend::openSystemMonitor() const
{
    const KService::Ptr service = resolveSystemMonitorService();
    if (!service) {
        return;
    }
    auto *job = new KIO::ApplicationLauncherJob(service);
    auto *delegate = new KNotificationJobUiDelegate(KJobUiDelegate::AutoErrorHandlingEnabled);
    job->setUiDelegate(delegate);
    job->start();
}

Backend::~Backend()
{
    s_instances.removeAll(this);
}

QObject *Backend::applet() const
{
    return m_applet.data();
}

void Backend::setApplet(QObject *appletObject)
{
    if (m_applet.data() == appletObject) {
        return;
    }
    if (auto *previous = qobject_cast<Plasma::Applet *>(m_applet.data())) {
        disconnect(previous, &Plasma::Applet::containmentChanged, this, &Backend::attachShellCapabilities);
        disconnect(previous, &Plasma::Applet::destroyedChanged, this, &Backend::attachShellCapabilities);
    }
    m_applet = appletObject;
    if (auto *current = qobject_cast<Plasma::Applet *>(appletObject)) {
        connect(current, &Plasma::Applet::containmentChanged, this, &Backend::attachShellCapabilities);
        connect(current, &Plasma::Applet::destroyedChanged, this, &Backend::attachShellCapabilities);
    }
    attachShellCapabilities();
    Q_EMIT appletChanged();
}

void Backend::attachShellCapabilities()
{
    auto *applet = qobject_cast<Plasma::Applet *>(m_applet.data());
    if (!applet || applet->destroyed()) {
        return;
    }
    auto *panel = PanelPopupHost::panelForApplet(applet);
    if (panel) {
        PanelPopupHost::ensureForPanel(panel);
    }
    auto *shell = panel ? panel->corona()
                        : (applet->containment() ? applet->containment()->corona() : nullptr);
    if (shell) {
        PanelPopupHost::installForShell(shell);
        ShellAppearanceMonitor::startForShell(shell);
        ShellShortcutRouter::ensureForShell(shell);
    }
}

void Backend::requestAppearanceSync()
{
    auto *applet = qobject_cast<Plasma::Applet *>(m_applet.data());
    if (!applet || applet->destroyed()) {
        return;
    }
    auto *panel = PanelPopupHost::panelForApplet(applet);
    auto *shell = panel ? panel->corona()
                        : (applet->containment() ? applet->containment()->corona() : nullptr);
    if (shell) {
        ShellAppearanceMonitor::requestSyncForShell(shell);
    }
}

bool Backend::isDestroyedApplet() const
{
    const auto *applet = qobject_cast<const Plasma::Applet *>(m_applet.data());
    return applet && applet->destroyed();
}

int Backend::screen() const
{
    return m_screen;
}

void Backend::setScreen(int screen)
{
    if (m_screen != screen) {
        m_screen = screen;
        Q_EMIT screenChanged();
    }
}

bool Backend::hasActiveTask() const
{
    return m_hasActiveTask;
}

void Backend::setHasActiveTask(bool active)
{
    if (m_hasActiveTask != active) {
        m_hasActiveTask = active;
        Q_EMIT hasActiveTaskChanged();
    }
}

bool Backend::showsOnlyCurrentScreen() const
{
    return m_showsOnlyCurrentScreen;
}

void Backend::setShowsOnlyCurrentScreen(bool shows)
{
    if (m_showsOnlyCurrentScreen != shows) {
        m_showsOnlyCurrentScreen = shows;
        Q_EMIT showsOnlyCurrentScreenChanged();
    }
}


QUrl Backend::tryDecodeApplicationsUrl(const QUrl &launcherUrl)
{
    if (launcherUrl.isValid() && launcherUrl.scheme() == QLatin1String("applications")) {
        const KService::Ptr service = KService::serviceByMenuId(launcherUrl.path());

        if (service) {
            return QUrl::fromLocalFile(service->entryPath());
        }
    }

    return launcherUrl;
}

QStringList Backend::applicationCategories(const QUrl &launcherUrl)
{
    const QUrl desktopEntryUrl = tryDecodeApplicationsUrl(launcherUrl);

    if (!desktopEntryUrl.isValid() || !desktopEntryUrl.isLocalFile() || !KDesktopFile::isDesktopFile(desktopEntryUrl.toLocalFile())) {
        return QStringList();
    }

    KDesktopFile desktopFile(desktopEntryUrl.toLocalFile());

    // Since we can't have dynamic jump list actions, at least add the user's "Places" for file managers.
    return desktopFile.desktopGroup().readXdgListEntry(QStringLiteral("Categories"));
}

QIcon Backend::resolveJumpListMenuIcon(const QString &iconName,
                                       const QString &actionText,
                                       const QString &storageId) const
{
    auto tryBareOrContextualRole = [this](const QString &raw) -> QIcon {
        if (raw.isEmpty()) {
            return {};
        }
        if (raw.contains(QLatin1Char('/'))) {
            return nativeMenuIcon(raw).value<QIcon>();
        }
        static int resolvedRev = -1;
        static QHash<QString, QString> stemToRole;
        if (resolvedRev != m_iconThemeRevision) {
            stemToRole.clear();
            resolvedRev = m_iconThemeRevision;
        }
        if (const auto it = stemToRole.constFind(raw); it != stemToRole.constEnd()) {
            return it.value().isEmpty() ? QIcon() : nativeMenuIcon(it.value()).value<QIcon>();
        }
        const QStringList stems = raw.endsWith(QStringLiteral("-symbolic"))
            ? QStringList{raw, raw.left(raw.size() - 9)}
            : QStringList{raw + QStringLiteral("-symbolic"), raw};
        static const auto contexts = {
            QStringLiteral("actions/"),
            QStringLiteral("status/"),
            QStringLiteral("devices/"),
            QStringLiteral("apps/"),
            QStringLiteral("categories/"),
            QStringLiteral("places/"),
            QStringLiteral("emblems/"),
        };
        for (const QString &stem : stems) {
            for (const QString &ctx : contexts) {
                const QString fullRole = ctx + stem;
                const QIcon ic = nativeMenuIcon(fullRole).value<QIcon>();
                if (!ic.isNull()) {
                    if (stemToRole.size() >= 256)
                        stemToRole.clear();
                    stemToRole.insert(raw, fullRole);
                    return ic;
                }
            }
        }
        stemToRole.insert(raw, QString());
        return {};
    };

    auto jumpListFallbackStem = [](const QString &text, const QString &key) -> QString {
        QString label = text;
        label.remove(QLatin1Char('&'));
        const QString combined = (key + QLatin1Char(' ') + label).trimmed().toLower();
        if (combined.isEmpty()) {
            return QStringLiteral("window-new-symbolic");
        }
        static const QRegularExpression reRecord(QStringLiteral("(record|screencast|录制|录像)"));
        static const QRegularExpression reRegion(QStringLiteral("(rectangular|region|矩形|区域)"));
        static const QRegularExpression reWindow(QStringLiteral("(window|窗口)"));
        if (reRecord.match(combined).hasMatch()) {
            if (reRegion.match(combined).hasMatch())
                return QStringLiteral("media-record-symbolic");
            if (reWindow.match(combined).hasMatch())
                return QStringLiteral("preferences-desktop-animations-symbolic");
            return QStringLiteral("camera-video-symbolic");
        }
        struct CompiledRule {
            QRegularExpression re;
            QString role;
        };
        static const QVector<CompiledRule> kRules = {
            {QRegularExpression(QStringLiteral("(private|incognito|inprivate|隐私|隐身|无痕|プライベート|시크릿|priv[éea]|приват)")), QStringLiteral("wm-inprivate-symbolic")},
            {QRegularExpression(QStringLiteral("(\\bcommunity\\b|社区|社群|论坛)")), QStringLiteral("preferences-desktop-feedback-symbolic")},
            {QRegularExpression(QStringLiteral("(\\bfriends?\\b|好友|朋友)")), QStringLiteral("preferences-system-users-symbolic")},
            {QRegularExpression(QStringLiteral("(profile|account|配置文件|配置方案|个人资料|账户|账号|プロファイル|프로필)")), QStringLiteral("user-identity-symbolic")},
            {QRegularExpression(QStringLiteral("(rectangular|region|crop|矩形|区域)")), QStringLiteral("transform-crop-symbolic")},
            {QRegularExpression(QStringLiteral("(cursor|pointer|光标|指针)")), QStringLiteral("preferences-desktop-cursors-symbolic")},
            {QRegularExpression(QStringLiteral("(active\\s*window|windowshot|活动窗口|当前窗口)")), QStringLiteral("window-symbolic")},
            {QRegularExpression(QStringLiteral("(entire\\s*desktop|whole\\s*desktop|fullscreenscreenshot|整个桌面|全桌面)")), QStringLiteral("view-fullscreen-symbolic")},
            {QRegularExpression(QStringLiteral("(fullscreen|full\\s*screen|current\\s*monitor|big\\s*picture|当前显示器|大屏幕|全屏)")), QStringLiteral("video-display-symbolic")},
            {QRegularExpression(QStringLiteral("(screenshot|capture|截图|捕获|拍照)")), QStringLiteral("camera-photo-symbolic")},
            {QRegularExpression(QStringLiteral("(\\bstore\\b|\\bshop\\b|商店|商城)")), QStringLiteral("applications-all-symbolic")},
            {QRegularExpression(QStringLiteral("(\\blibrary\\b|游戏库|^库$|\\s库$)")), QStringLiteral("preferences-desktop-gaming-symbolic")},
            {QRegularExpression(QStringLiteral("(\\bservers?\\b|服务器)")), QStringLiteral("network-wired-symbolic")},
            {QRegularExpression(QStringLiteral("(\\bnews\\b|新闻|资讯)")), QStringLiteral("view-list-details-symbolic")},
            {QRegularExpression(QStringLiteral("(\\btab\\b|new\\s*tab|标签页|分页|タブ|탭)")), QStringLiteral("tab-new-symbolic")},
            {QRegularExpression(QStringLiteral("(setting|preferenc|configure|设置|首选项)")), QStringLiteral("configure-symbolic")},
            {QRegularExpression(QStringLiteral("(update|更新)")), QStringLiteral("update-low-symbolic")},
        };
        for (const auto &rule : kRules) {
            if (rule.re.match(combined).hasMatch()) {
                return rule.role;
            }
        }
        return QStringLiteral("window-new-symbolic");
    };

    static const QHash<QString, QString> kKcmOverrides = {
        {QStringLiteral("kcm_plasmakeyboard"), QStringLiteral("input-keyboard-virtual-symbolic")},
        {QStringLiteral("kcm_virtualkeyboard"), QStringLiteral("input-keyboard-virtual-symbolic")},
        {QStringLiteral("kcm_recentfiles"), QStringLiteral("document-open-recent-symbolic")},
        {QStringLiteral("kcm_desktoptheme"), QStringLiteral("plasma-symbolic")},
        {QStringLiteral("kcm_style"), QStringLiteral("preferences-desktop-default-applications-symbolic")},
        {QStringLiteral("kcm_kwindecoration"), QStringLiteral("window-symbolic")},
        {QStringLiteral("kcm_kwinxwayland"), QStringLiteral("window-symbolic")},
        {QStringLiteral("kcm_wayland"), QStringLiteral("window-symbolic")},
        {QStringLiteral("kcm_soundtheme"), QStringLiteral("wm-start-music-symbolic")},
        {QStringLiteral("kcm_qtquicksettings"), QStringLiteral("preferences-desktop-effects-symbolic")},
        {QStringLiteral("kcm_solid_actions"), QStringLiteral("drive-removable-media-symbolic")},
    };
    QString kcmId = storageId.trimmed().toLower();
    if (kcmId.endsWith(QStringLiteral(".desktop"))) {
        kcmId.chop(8);
    }
    if (const auto kit = kKcmOverrides.constFind(kcmId); kit != kKcmOverrides.constEnd()) {
        return tryBareOrContextualRole(kit.value());
    }

    QString clean = iconName.trimmed();
    if (clean.endsWith(QStringLiteral(".svg"), Qt::CaseInsensitive)) {
        clean.chop(4);
    }
    if (const qsizetype slash = clean.lastIndexOf(QLatin1Char('/')); slash >= 0) {
        clean = clean.mid(slash + 1);
    }

    QString label = actionText;
    label.remove(QLatin1Char('&'));
    const QString lowerLabel = label.trimmed().toLower();

    static const QRegularExpression reVirtualKb(
        QStringLiteral("(屏幕键盘|虚拟键盘|触控键盘|on-screen\\s*keyboard|virtual\\s*keyboard|touch\\s*keyboard|화면\\s*키보드|スクリーン\\s*キーボード|bildschirmtastatur|clavier\\s*visuel|teclado\\s*en\\s*pantalla)"));
    static const QRegularExpression reRecentFiles(QStringLiteral("(最近文件|近期文件|recent\\s*files)"));
    static const QHash<QString, QString> kDirectAliases = {
        {QStringLiteral("krunner"), QStringLiteral("plasma-search-symbolic")},
        {QStringLiteral("org.kde.krunner"), QStringLiteral("plasma-search-symbolic")},
        {QStringLiteral("plasma-search"), QStringLiteral("plasma-search-symbolic")},
        {QStringLiteral("baloo"), QStringLiteral("plasma-search-symbolic")},
        {QStringLiteral("dolphin"), QStringLiteral("system-file-manager-symbolic")},
        {QStringLiteral("org.kde.dolphin"), QStringLiteral("system-file-manager-symbolic")},
        {QStringLiteral("system-file-manager"), QStringLiteral("system-file-manager-symbolic")},
        {QStringLiteral("konsole"), QStringLiteral("utilities-terminal-symbolic")},
        {QStringLiteral("org.kde.konsole"), QStringLiteral("utilities-terminal-symbolic")},
        {QStringLiteral("yakuake"), QStringLiteral("utilities-terminal-symbolic")},
        {QStringLiteral("org.kde.yakuake"), QStringLiteral("utilities-terminal-symbolic")},
        {QStringLiteral("terminal"), QStringLiteral("utilities-terminal-symbolic")},
        {QStringLiteral("utilities-terminal"), QStringLiteral("utilities-terminal-symbolic")},
        {QStringLiteral("systemsettings"), QStringLiteral("preferences-system-symbolic")},
        {QStringLiteral("org.kde.systemsettings"), QStringLiteral("preferences-system-symbolic")},
        {QStringLiteral("preferences-system"), QStringLiteral("preferences-system-symbolic")},
        {QStringLiteral("discover"), QStringLiteral("applications-all-symbolic")},
        {QStringLiteral("org.kde.discover"), QStringLiteral("applications-all-symbolic")},
        {QStringLiteral("plasmadiscover"), QStringLiteral("applications-all-symbolic")},
        {QStringLiteral("software-store"), QStringLiteral("applications-all-symbolic")},
        {QStringLiteral("system-software-install"), QStringLiteral("applications-all-symbolic")},
        {QStringLiteral("plasma-systemmonitor"), QStringLiteral("speedometer-symbolic")},
        {QStringLiteral("org.kde.plasma-systemmonitor"), QStringLiteral("speedometer-symbolic")},
        {QStringLiteral("ksysguard"), QStringLiteral("speedometer-symbolic")},
        {QStringLiteral("utilities-system-monitor"), QStringLiteral("speedometer-symbolic")},
        {QStringLiteral("gwenview"), QStringLiteral("insert-image-symbolic")},
        {QStringLiteral("org.kde.gwenview"), QStringLiteral("insert-image-symbolic")},
        {QStringLiteral("multimedia-photo-viewer"), QStringLiteral("insert-image-symbolic")},
        {QStringLiteral("accessories-image-viewer"), QStringLiteral("insert-image-symbolic")},
        {QStringLiteral("preferences-desktop-theme-global"), QStringLiteral("preferences-desktop-theme-global-symbolic")},
        {QStringLiteral("preferences-desktop-theme"), QStringLiteral("preferences-desktop-theme-symbolic")},
        {QStringLiteral("preferences-desktop-plasma-theme"), QStringLiteral("plasma-symbolic")},
        {QStringLiteral("preferences-desktop-theme-applications"), QStringLiteral("preferences-desktop-default-applications-symbolic")},
        {QStringLiteral("preferences-desktop-theme-windowdecorations"), QStringLiteral("window-symbolic")},
        {QStringLiteral("xorg"), QStringLiteral("window-symbolic")},
        {QStringLiteral("wayland"), QStringLiteral("window-symbolic")},
        {QStringLiteral("preferences-system-power-management"), QStringLiteral("preferences-system-power-management-symbolic")},
        {QStringLiteral("ktip"), QStringLiteral("dialog-information-symbolic")},
        {QStringLiteral("dialog-information"), QStringLiteral("dialog-information-symbolic")},
        {QStringLiteral("redshift-status-on"), QStringLiteral("wm-night-light-symbolic")},
        {QStringLiteral("lighttable"), QStringLiteral("lighttable-symbolic")},
        {QStringLiteral("emblem-music-symbolic"), QStringLiteral("wm-start-music-symbolic")},
        {QStringLiteral("emblem-music"), QStringLiteral("wm-start-music-symbolic")},
        {QStringLiteral("update-low"), QStringLiteral("update-low-symbolic")},
        {QStringLiteral("update-medium"), QStringLiteral("update-low-symbolic")},
        {QStringLiteral("update-high"), QStringLiteral("update-low-symbolic")},
        {QStringLiteral("update-none"), QStringLiteral("update-low-symbolic")},
        {QStringLiteral("view-private"), QStringLiteral("wm-inprivate-symbolic")},
        {QStringLiteral("view-private-symbolic"), QStringLiteral("wm-inprivate-symbolic")},
        {QStringLiteral("fcitx"), QStringLiteral("input-keyboard-symbolic")},
        {QStringLiteral("org.fcitx.fcitx5"), QStringLiteral("input-keyboard-symbolic")},
    };

    QString mapped = clean;
    if (clean == QLatin1String("input-keyboard") && reVirtualKb.match(lowerLabel).hasMatch()) {
        mapped = QStringLiteral("input-keyboard-virtual-symbolic");
    } else if (clean == QLatin1String("preferences-system-time") && reRecentFiles.match(lowerLabel).hasMatch()) {
        mapped = QStringLiteral("document-open-recent-symbolic");
    } else if (const auto ait = kDirectAliases.constFind(clean); ait != kDirectAliases.constEnd()) {
        mapped = ait.value();
    }

    if (!mapped.isEmpty()) {
        if (const QIcon direct = tryBareOrContextualRole(mapped); !direct.isNull()) {
            return direct;
        }
    }
    return tryBareOrContextualRole(jumpListFallbackStem(actionText, storageId));
}

QVariantList Backend::jumpListActions(const QUrl &launcherUrl, QObject *parent)
{
    QVariantList actions;

    if (!parent) {
        return actions;
    }

    QUrl desktopEntryUrl = tryDecodeApplicationsUrl(launcherUrl);

    if (!desktopEntryUrl.isValid() || !desktopEntryUrl.isLocalFile() || !KDesktopFile::isDesktopFile(desktopEntryUrl.toLocalFile())) {
        return actions;
    }

    const KService::Ptr service = KService::serviceByDesktopPath(desktopEntryUrl.toLocalFile());
    if (!service) {
        return actions;
    }

    if (service->storageId() == QLatin1String("systemsettings.desktop")) {
        actions = systemSettingsActions(parent);
        if (!actions.isEmpty()) {
            return actions;
        }
    }

    const auto jumpListActions = service->actions();

    for (const KServiceAction &serviceAction : jumpListActions) {
        if (serviceAction.noDisplay()) {
            continue;
        }

        QAction *action = new QAction(parent);
        action->setText(serviceAction.text());
        if (serviceAction.isSeparator()) {
            action->setSeparator(true);
        } else {
            action->setIcon(resolveJumpListMenuIcon(serviceAction.icon(), serviceAction.text(), serviceAction.name()));
        }

        connect(action, &QAction::triggered, this, [serviceAction]() {
            auto *job = new KIO::ApplicationLauncherJob(serviceAction);
            auto *delegate = new KNotificationJobUiDelegate;
            delegate->setAutoErrorHandlingEnabled(true);
            job->setUiDelegate(delegate);
            job->start();
        });

        actions << QVariant::fromValue<QAction *>(action);
    }

    return actions;
}

QVariantList Backend::systemSettingsActions(QObject *parent) const
{
    QVariantList actions;

    if (m_activityManagerPluginsSettings.whatToRemember() == NoApplications) {
        return actions;
    }

    auto query = AllResources | Agent(QStringLiteral("org.kde.systemsettings")) | HighScoredFirst | Limit(5);

    ResultSet results(query);

    QStringList ids;
    for (const ResultSet::Result &result : results) {
        ids << QUrl(result.resource()).path();
    }

    if (ids.count() < 5) {
        // We'll load the default set of settings from its jump list actions.
        return actions;
    }

    for (const QString &id : std::as_const(ids)) {
        KService::Ptr service = KService::serviceByStorageId(id);
        if (!service || !service->isValid()) {
            continue;
        }

        QAction *action = new QAction(parent);
        action->setText(service->name());
        action->setIcon(resolveJumpListMenuIcon(service->icon(), service->name(), service->storageId()));

        connect(action, &QAction::triggered, this, [service]() {
            auto *job = new KIO::ApplicationLauncherJob(service);
            auto *delegate = new KNotificationJobUiDelegate;
            delegate->setAutoErrorHandlingEnabled(true);
            job->setUiDelegate(delegate);
            job->start();
        });

        actions << QVariant::fromValue<QAction *>(action);
    }
    return actions;
}

QVariantList Backend::placesActions(const QUrl &launcherUrl, bool showAllPlaces, QObject *parent)
{
    if (!parent) {
        return QVariantList();
    }

    QUrl desktopEntryUrl = tryDecodeApplicationsUrl(launcherUrl);

    if (!desktopEntryUrl.isValid() || !desktopEntryUrl.isLocalFile() || !KDesktopFile::isDesktopFile(desktopEntryUrl.toLocalFile())) {
        return QVariantList();
    }

    QVariantList actions;

    // Since we can't have dynamic jump list actions, at least add the user's "Places" for file managers.
    if (!applicationCategories(launcherUrl).contains(QLatin1String("FileManager"))) {
        return actions;
    }

    QString previousGroup;
    QMenu *subMenu = nullptr;

    std::unique_ptr<KFilePlacesModel> placesModel(new KFilePlacesModel());
    for (int i = 0; i < placesModel->rowCount(); ++i) {
        QModelIndex idx = placesModel->index(i, 0);

        if (placesModel->isHidden(idx)) {
            continue;
        }

        const QString &title = idx.data(Qt::DisplayRole).toString();
        const QIcon &icon = idx.data(Qt::DecorationRole).value<QIcon>();
        const QUrl &url = idx.data(KFilePlacesModel::UrlRole).toUrl();

        QAction *placeAction = new QAction(icon, title, parent);

        connect(placeAction, &QAction::triggered, this, [url, desktopEntryUrl] {
            KService::Ptr service = KService::serviceByDesktopPath(desktopEntryUrl.toLocalFile());
            if (!service) {
                return;
            }

            auto *job = new KIO::ApplicationLauncherJob(service);
            auto *delegate = new KNotificationJobUiDelegate;
            delegate->setAutoErrorHandlingEnabled(true);
            job->setUiDelegate(delegate);

            job->setUrls({url});
            job->start();
        });

        const QString &groupName = idx.data(KFilePlacesModel::GroupRole).toString();
        if (previousGroup.isEmpty()) { // Skip first group heading.
            previousGroup = groupName;
        }

        // Put all subsequent categories into a submenu.
        if (previousGroup != groupName) {
            QAction *subMenuAction = new QAction(groupName, parent);
            subMenuAction->setIcon(nativeMenuIcon(QStringLiteral("actions/folder-symbolic")).value<QIcon>());
            subMenu = new QMenu();
            // Breeze and Oxygen have rounded corners on menus. They set this attribute in polish()
            // but at that time the underlying surface has already been created where setting this
            // flag makes no difference anymore (Bug 385311)
            subMenu->setAttribute(Qt::WA_TranslucentBackground);
            // Cannot parent a QMenu to a QAction, need to delete it manually.
            connect(parent, &QObject::destroyed, subMenu, &QObject::deleteLater);
            subMenuAction->setMenu(subMenu);

            actions << QVariant::fromValue(subMenuAction);

            previousGroup = groupName;
        }

        if (subMenu) {
            subMenu->addAction(placeAction);
        } else {
            actions << QVariant::fromValue(placeAction);
        }
    }

    // There is nothing more frustrating than having a "More" entry that ends up showing just one or two
    // additional entries. Therefore we truncate to max. 5 entries only if there are more than 7 in total.
    if (!showAllPlaces && actions.count() > 7) {
        const int totalActionCount = actions.count();

        while (actions.count() > 5) {
            actions.removeLast();
        }

        QAction *action = new QAction(parent);
        action->setIcon(nativeMenuIcon(QStringLiteral("actions/view-more-symbolic")).value<QIcon>());
        action->setText(i18ncp("Show all user Places", "%1 more Place…", "%1 more Places…", totalActionCount - actions.count()));
        connect(action, &QAction::triggered, this, &Backend::showAllPlaces);
        actions << QVariant::fromValue(action);
    }

    return actions;
}

QVariantList Backend::recentDocumentActions(const QUrl &launcherUrl, QObject *parent)
{
    QVariantList actions;
    if (!parent) {
        return actions;
    }

    if (m_activityManagerPluginsSettings.whatToRemember() == NoApplications) {
        return actions;
    }

    QUrl desktopEntryUrl = tryDecodeApplicationsUrl(launcherUrl);

    if (!desktopEntryUrl.isValid() || !desktopEntryUrl.isLocalFile() || !KDesktopFile::isDesktopFile(desktopEntryUrl.toLocalFile())) {
        return QVariantList();
    }

    QString desktopName = desktopEntryUrl.fileName();
    QString storageId = desktopName;

    if (storageId.endsWith(QLatin1String(".desktop"))) {
        storageId = storageId.left(storageId.length() - 8);
    }

    auto query = UsedResources | RecentlyUsedFirst | Agent(storageId) | Type::any() | Activity::current();

    ResultSet results(query);

    ResultSet::const_iterator resultIt = results.begin();

    int actionCount = 0;

    bool allFolders = true;
    bool allDownloads = true;
    bool allRemoteWithoutFileName = true;
    const QString downloadsPath = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);

    while (actionCount < 5 && resultIt != results.end()) {
        const QString resource = (*resultIt).resource();
        const QString mimetype = (*resultIt).mimetype();
        const QUrl url = (*resultIt).url();
        ++resultIt;

        if (!url.isValid()) {
            continue;
        }

        allFolders = allFolders && mimetype == QLatin1String("inode/directory");
        allDownloads = allDownloads && url.toLocalFile().startsWith(downloadsPath);
        allRemoteWithoutFileName = allRemoteWithoutFileName && !url.isLocalFile() && url.fileName().isEmpty();

        QString name;

        if (url.isLocalFile() && !url.fileName().isEmpty()) {
            name = url.fileName();
        } else {
            name = url.toDisplayString();
        }

        QAction *action = new QAction(parent);
        action->setText(name);
        QIcon mimeIcon = QIcon::fromTheme(KIO::iconNameForUrl(url));
        if (mimeIcon.isNull()) {
            mimeIcon = QIcon::fromTheme(QStringLiteral("application-octet-stream"));
        }
        action->setIcon(mimeIcon);
        action->setProperty("agent", storageId);
        action->setProperty("entryPath", desktopEntryUrl);
        action->setProperty("mimeType", mimetype);
        action->setData(url);
        connect(action, &QAction::triggered, this, &Backend::handleRecentDocumentAction);

        actions << QVariant::fromValue<QAction *>(action);

        ++actionCount;
    }

    if (actionCount > 0) {
        // Overrides section heading on QML side
        if (allDownloads) {
            actions.prepend(i18n("Recent Downloads"));
        } else if (allRemoteWithoutFileName) {
            actions.prepend(i18n("Recent Connections"));
        } else if (allFolders) {
            actions.prepend(i18n("Recent Places"));
        }

        QAction *separatorAction = new QAction(parent);
        separatorAction->setSeparator(true);
        actions << QVariant::fromValue<QAction *>(separatorAction);

        QAction *action = new QAction(parent);
        if (allDownloads) {
            action->setText(i18nc("@action:inmenu", "Forget Recent Downloads"));
        } else if (allRemoteWithoutFileName) {
            action->setText(i18nc("@action:inmenu", "Forget Recent Connections"));
        } else if (allFolders) {
            action->setText(i18nc("@action:inmenu", "Forget Recent Places"));
        } else {
            action->setText(i18nc("@action:inmenu", "Forget Recent Files"));
        }
        action->setIcon(nativeMenuIcon(QStringLiteral("actions/wm-clear-recent-symbolic")).value<QIcon>());
        action->setProperty("agent", storageId);
        connect(action, &QAction::triggered, this, &Backend::handleRecentDocumentAction);
        actions << QVariant::fromValue<QAction *>(action);
    }

    return actions;
}

void Backend::handleRecentDocumentAction() const
{
    const QAction *action = qobject_cast<QAction *>(sender());

    if (!action) {
        return;
    }

    const QString agent = action->property("agent").toString();

    if (agent.isEmpty()) {
        return;
    }

    const QString desktopPath = action->property("entryPath").toUrl().toLocalFile();
    const QUrl url = action->data().toUrl();

    if (desktopPath.isEmpty() || url.isEmpty()) {
        auto query = UsedResources | Agent(agent) | Type::any() | Activity::current();

        KAStats::forgetResources(query);

        return;
    }

    KService::Ptr service = KService::serviceByDesktopPath(desktopPath);

    if (!service) {
        return;
    }

    // prevents using a service file that does not support opening a mime type for a file it created
    // for instance spectacle
    const auto mimetype = action->property("mimeType").toString();
    if (!mimetype.isEmpty() && mimetype != QLatin1String("application/octet-stream")) {
        if (!service->hasMimeType(mimetype)) {
            // needs to find the application that supports this mimetype
            service = KApplicationTrader::preferredService(mimetype);

            if (!service) {
                // no service found to handle the mimetype
                return;
            } else {
                qCWarning(TASKMANAGER_DEBUG) << "Preventing the file to open with " << service->desktopEntryName() << "no alternative found";
            }
        }
    }

    auto *job = new KIO::ApplicationLauncherJob(service);
    auto *delegate = new KNotificationJobUiDelegate;
    delegate->setAutoErrorHandlingEnabled(true);
    job->setUiDelegate(delegate);
    job->setUrls({url});
    job->start();
}

void Backend::setActionGroup(QAction *action) const
{
    if (action) {
        action->setActionGroup(m_actionGroup);
    }
}

QRect Backend::globalRect(QQuickItem *item) const
{
    if (!item || !item->window()) {
        return QRect();
    }

    QRect iconRect(0, 0, qRound(item->width()), qRound(item->height()));
    iconRect.moveTopLeft(item->mapToScene(QPointF(0.0, 0.0)).toPoint());
    iconRect.moveTopLeft(item->window()->mapToGlobal(iconRect.topLeft()));

    return iconRect;
}

bool Backend::isApplication(const QUrl &url) const
{
    if (!url.isValid() || !url.isLocalFile()) {
        return false;
    }

    const QString &localPath = url.toLocalFile();

    if (!KDesktopFile::isDesktopFile(localPath)) {
        return false;
    }

    KDesktopFile desktopFile(localPath);
    return desktopFile.hasApplicationType();
}

qint64 Backend::parentPid(qint64 pid) const
{
    KSysGuard::Processes procs;
    procs.updateOrAddProcess(pid);

    KSysGuard::Process *proc = procs.getProcess(pid);
    if (!proc) {
        return -1;
    }

    int parentPid = proc->parentPid();
    if (parentPid != -1) {
        procs.updateOrAddProcess(parentPid);

        KSysGuard::Process *parentProc = procs.getProcess(parentPid);
        if (!parentProc) {
            return -1;
        }

        if (!proc->cGroup().isEmpty() && parentProc->cGroup() == proc->cGroup()) {
            return parentProc->pid();
        }
    }

    return -1;
}

void Backend::setupShortcuts()
{
    static std::once_flag once;
    std::call_once(once, [] {
        auto *collection = new KActionCollection(QCoreApplication::instance());

        auto *activatePreviousTaskAction = collection->addAction(QStringLiteral("activate previous task manager entry"));
        QObject::connect(activatePreviousTaskAction, &QAction::triggered, collection, [](bool) {
            dispatchActivatePreviousTask();
        });
        activatePreviousTaskAction->setText(i18n("Activate Previous Task Manager Entry"));
        KGlobalAccel::self()->setGlobalShortcut(activatePreviousTaskAction, QList<QKeySequence>() << QKeySequence(Qt::META | Qt::CTRL | Qt::Key_PageUp));

        auto *activateNextTaskAction = collection->addAction(QStringLiteral("activate next task manager entry"));
        QObject::connect(activateNextTaskAction, &QAction::triggered, collection, [](bool) {
            dispatchActivateNextTask();
        });
        activateNextTaskAction->setText(i18n("Activate Next Task Manager Entry"));
        KGlobalAccel::self()->setGlobalShortcut(activateNextTaskAction, QList<QKeySequence>() << QKeySequence(Qt::META | Qt::CTRL | Qt::Key_PageDown));

        auto *moveTaskBackwardAction = collection->addAction(QStringLiteral("move active task to left"));
        QObject::connect(moveTaskBackwardAction, &QAction::triggered, collection, [](bool) {
            dispatchMoveActiveTaskBackward();
        });
        moveTaskBackwardAction->setText(i18n("Move Active Task Manager Entry Backward"));
        KGlobalAccel::self()->setGlobalShortcut(moveTaskBackwardAction,
                                                QList<QKeySequence>() << QKeySequence(Qt::META | Qt::CTRL | Qt::SHIFT | Qt::Key_PageUp));

        auto *moveTaskForwardAction = collection->addAction(QStringLiteral("move active task to right"));
        QObject::connect(moveTaskForwardAction, &QAction::triggered, collection, [](bool) {
            dispatchMoveActiveTaskForward();
        });
        moveTaskForwardAction->setText(i18n("Move Active Task Manager Entry Forward"));
        KGlobalAccel::self()->setGlobalShortcut(moveTaskForwardAction,
                                                QList<QKeySequence>() << QKeySequence(Qt::META | Qt::CTRL | Qt::SHIFT | Qt::Key_PageDown));

        for (int i = 0; i < 10; ++i) {
            const int entryNumber = i + 1;
            const auto key = static_cast<Qt::Key>(Qt::Key_0 + (entryNumber % 10));

            QAction *action = collection->addAction(QStringLiteral("activate task manager entry %1").arg(QString::number(entryNumber)));
            action->setText(i18n("Activate Task Manager Entry %1", entryNumber));
            KGlobalAccel::setGlobalShortcut(action, entryNumber < 10 ? QKeySequence(Qt::META | key) : QKeySequence());
            QObject::connect(action, &QAction::triggered, collection, [i](bool) {
                dispatchActivateTaskAtIndex(i);
            });
        }
    });
}

Backend *Backend::findTargetBackend()
{
    // Prefer a bar that shows tasks from all screens so that cycling
    // shortcuts can see the full task list.  Screen-filtered bars are
    // only used as fallback when no full-view bar has the active task.
    // This avoids trapping shortcuts on a screen-filtered bar that may
    // only have a single task to cycle through (e.g. when a grouped app
    // has its only visible child on that screen).

    Backend *fallback = nullptr;

    for (auto *instance : std::as_const(s_instances)) {
        if (instance->isDestroyedApplet() || !instance->m_hasActiveTask) {
            continue;
        }
        if (!instance->m_showsOnlyCurrentScreen) {
            return instance;
        }
        if (!fallback) {
            fallback = instance;
        }
    }

    return fallback;
}

void Backend::dispatchActivateTaskAtIndex(int index)
{
    // Prefer the same priority order as the other task shortcuts:
    // 1. Non-screen-filtered taskbar with the active task
    // 2. Screen-filtered taskbar with the active task
    if (auto *target = findTargetBackend()) {
        Q_EMIT target->activateTaskAtIndexRequested(index);
        return;
    }

    // If no task is active on any taskmanager (e.g. the user wants to
    // launch a pinned app), fallback: prefer a non-screen-filtered
    // instance, then the first available instance.
    Backend *fallback = nullptr;
    for (auto *instance : std::as_const(s_instances)) {
        if (instance->isDestroyedApplet()) {
            continue;
        }
        if (!instance->m_showsOnlyCurrentScreen) {
            Q_EMIT instance->activateTaskAtIndexRequested(index);
            return;
        }
        if (!fallback) {
            fallback = instance;
        }
    }
    if (fallback) {
        Q_EMIT fallback->activateTaskAtIndexRequested(index);
    }
}

void Backend::dispatchActivatePreviousTask()
{
    if (auto *target = findTargetBackend()) {
        Q_EMIT target->activatePreviousTaskRequested();
    }
}

void Backend::dispatchActivateNextTask()
{
    if (auto *target = findTargetBackend()) {
        Q_EMIT target->activateNextTaskRequested();
    }
}

void Backend::dispatchMoveActiveTaskBackward()
{
    if (auto *target = findTargetBackend()) {
        Q_EMIT target->moveActiveTaskBackwardRequested();
    }
}

void Backend::dispatchMoveActiveTaskForward()
{
    if (auto *target = findTargetBackend()) {
        Q_EMIT target->moveActiveTaskForwardRequested();
    }
}

#include "moc_backend.cpp"

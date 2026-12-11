// SPDX-License-Identifier: GPL-3.0-or-later
#include "menulayout.h"
#include "panelpopuphost.h"
#include "popupeffects.h"
#include "shellappearancemonitor.h"
#include "shellshortcutrouter.h"
#include <KAuthorized>
#include <KConfig>
#include <KConfigGroup>
#include <KSharedConfig>
#include <KPluginFactory>
#include <KService>
#include <KTerminalLauncherJob>
#include <KWindowEffects>
#include <Plasma/Applet>
#include <Plasma/Containment>
#include <Plasma/ContainmentActions>
#include <Plasma/Corona>
#include <Plasma/PluginLoader>
#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QEvent>
#include <QFileInfo>
#include <QMetaObject>
#include <QPainterPath>
#include <QPalette>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegion>
#include <QSet>
#include <QStandardPaths>
#include <QSurfaceFormat>
#include <QTimer>
#include <QUrl>
#include <QWindow>
#include <memory>

class NativeDesktopMenu final : public Plasma::ContainmentActions
{
    Q_OBJECT
public:
    NativeDesktopMenu(QObject *parent, const QVariantList &args)
        : Plasma::ContainmentActions(parent, args)
        , m_openTerminal(this)
    {
        connect(&m_openTerminal, &QAction::triggered, this, [this] { launchDesktopTerminal(); });
        if (qApp) qApp->installEventFilter(this);
    }
    ~NativeDesktopMenu() override
    {
        if (qApp) qApp->removeEventFilter(this);
    }
    void restore(const KConfigGroup &config) override
    {
        if (auto *desktop = containment(); desktop && desktop->corona()) {
            auto *shell = desktop->corona();
            PanelPopupHost::installForShell(shell);
            ShellAppearanceMonitor::startForShell(shell);
            ShellShortcutRouter::ensureForShell(shell);
        }
        if (!m_native)
            m_native.reset(Plasma::PluginLoader::self()->loadContainmentActions(
                containment(), QStringLiteral("org.kde.contextmenu")));
        if (!m_native) {
            qCritical() << "Windows Modern: native KDE context menu plugin unavailable";
            return;
        }
        m_native->setContainment(containment());
        m_native->restore(config);
    }
    void save(KConfigGroup &config) override
    {
        if (m_native) m_native->save(config);
    }
    QWidget *createConfigurationInterface(QWidget *parent) override
    {
        return m_native ? m_native->createConfigurationInterface(parent) : nullptr;
    }
    void configurationAccepted() override
    {
        if (m_native) m_native->configurationAccepted();
    }
    QList<QAction *> contextualActions() override
    {
        auto *desktop = containment();
        if (!desktop) return {};
        const auto stock = m_native ? m_native->contextualActions() : desktop->contextualActions();
        if (desktop->containmentType() != Plasma::Containment::Desktop) return {};
        // Reuse FolderModel's real refresh action, even though the stock
        // background menu does not expose it. Never add an unconnected row.
        QAction *refresh = nullptr;
        QAction *undo = DesktopMenuLayout::named(stock, QStringLiteral("undo"));
        // The New action may be owned by KNewFileMenu or KActionCollection,
        // not directly by FolderModel. Search its real QObject ownership chain.
        for (const auto &name : {QStringLiteral("newMenu"), QStringLiteral("paste"), QStringLiteral("undo")}) {
            auto *action = DesktopMenuLayout::named(stock, name);
            for (auto *model = action ? action->parent() : nullptr; model; model = model->parent()) {
                if (model->metaObject()->indexOfMethod("action(QString)") < 0) continue;
                if (!refresh)
                    QMetaObject::invokeMethod(model, "action", Qt::DirectConnection,
                        Q_RETURN_ARG(QAction *, refresh), Q_ARG(QString, QStringLiteral("refresh")));
                if (!undo)
                    QMetaObject::invokeMethod(model, "action", Qt::DirectConnection,
                        Q_RETURN_ARG(QAction *, undo), Q_ARG(QString, QStringLiteral("undo")));
                if (refresh && undo) break;
            }
            if (refresh && undo) break;
        }
        return m_layout.build(stock, refresh, desktop->internalAction(QStringLiteral("configure")),
                              undo, terminalAvailable() ? &m_openTerminal : nullptr);
    }
protected:
    static bool isPanelMenu(const QMenu *menu)
    {
        if (!menu)
            return false;
        QList<const QMenu *> pending{menu};
        QSet<const QMenu *> visited;
        while (!pending.isEmpty()) {
            const QMenu *current = pending.takeLast();
            if (!current || visited.contains(current))
                continue;
            visited.insert(current);
            if (current->property("wmDesktopMenuPanel").toBool())
                return true;
            if (const auto *parentMenu = qobject_cast<const QMenu *>(current->parentWidget()))
                pending.append(parentMenu);
            if (const QAction *ma = current->menuAction()) {
                for (QObject *owner : ma->associatedObjects()) {
                    if (const auto *ownerMenu = qobject_cast<const QMenu *>(owner))
                        pending.append(ownerMenu);
                }
            }
            for (const QObject *obj = current->parent(); obj; obj = obj->parent()) {
                if (const auto *item = qobject_cast<const QQuickItem *>(obj)) {
                    if (const auto *win = item->window(); win && win->inherits("PanelView"))
                        return true;
                }
            }
            // Plasma attaches its native context QMenu to the PanelView (or to an
            // applet popup such as the System Tray overflow flyout anchored to PanelView).
            // Follow popup parents for native submenus, not settings dialogs.
            const auto *window = current->windowHandle();
            for (auto *parent = window ? window->transientParent() : nullptr;
                 parent; parent = parent->transientParent()) {
                if (parent->inherits("PanelView"))
                    return true;
                if (parent->type() != Qt::Popup
                    && !parent->inherits("PlasmaQuick::PopupPlasmaWindow")
                    && !parent->inherits("PlasmaQuick::Dialog"))
                    break;
            }
        }
        return false;
    }

    static void applyNativePanelActionRoles(QMenu *menu)
    {
        if (!menu || menu->property("wmDesktopMenuPreserveIcons").toBool())
            return;
        // Libplasma owns these built-in actions. Identify them by the
        // actual internal action, not a translated label or QIcon::name()
        // (which is empty for a pixmap-backed icon).
        static constexpr struct {
            const char *id;
            const char *role;
        } roles[] = {
            {"configure", "actions/configure-symbolic"},
            {"remove", "actions/edit-delete-symbolic"},
            {"alternatives", "actions/widget-alternatives-symbolic"},
            {"add widgets", "actions/view-group-symbolic"},
        };
        for (auto *action : menu->actions()) {
            if (!action || action->isSeparator()
                || action->property("wmMenuPreserveColorIcon").toBool()
                || action->property("wmMenuNativeRole").isValid())
                continue;
            auto *applet = qobject_cast<Plasma::Applet *>(action->parent());
            if (!applet)
                continue;
            for (const auto &role : roles) {
                if (applet->internalAction(QString::fromLatin1(role.id)) == action) {
                    action->setProperty("wmMenuNativeRole", QString::fromLatin1(role.role));
                    break;
                }
            }
        }
    }

    static void syncMenuAppearance(QMenu *menu, bool panelMenu = false)
    {
        if (!menu || !qApp) return;
        // Desktop surfaces follow the Plasma theme, even when Qt apps
        // still use their previous Kvantum palette after a live switch.
        const auto plasmaConfig = KSharedConfig::openConfig(QStringLiteral("plasmarc"), KConfig::CascadeConfig);
        const auto name = KConfigGroup(plasmaConfig, QStringLiteral("Theme")).readEntry("name", QString());
        const auto globalConfig = KSharedConfig::openConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
        const auto scheme = KConfigGroup(globalConfig, QStringLiteral("General")).readEntry("ColorScheme", QString());
        const bool dark = DesktopMenuLayout::darkMode(name, scheme,
            qApp->palette().color(QPalette::Window).lightness() < 128);
        const auto kwinConfig = KSharedConfig::openConfig(QStringLiteral("kwinrc"), KConfig::CascadeConfig);
        const bool blurPlugin = KConfigGroup(kwinConfig, QStringLiteral("Plugins"))
                                    .readEntry("blurEnabled", true);
        const bool translucent = PopupEffects::transparencyEffectsEnabled()
            && blurPlugin && KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
        if (panelMenu)
            applyNativePanelActionRoles(menu);
        DesktopMenuLayout::applyAppearance(menu, dark, translucent, panelMenu);
    }

    static void ensureAlphaFormatBeforeCreate(QWindow *win)
    {
        if (!win || win->handle()) return;
        QSurfaceFormat fmt = win->format();
        if (fmt.alphaBufferSize() < 8) {
            fmt.setAlphaBufferSize(8);
            win->setFormat(fmt);
        }
    }

    static void updateMenuBlur(QMenu *menu, bool requireVisible = true)
    {
        if (!menu || (requireVisible && !menu->isVisible())) return;
        QWindow *win = menu->windowHandle();
        if (!win) return;
        ensureAlphaFormatBeforeCreate(win);
        const bool translucent = menu->property("wmDesktopMenuTranslucent").toBool();
        const QSize sz = (menu->width() > 3 && menu->height() > 3) ? menu->size() : menu->sizeHint();
        if (translucent && sz.width() > 3 && sz.height() > 3) {
            QPainterPath path;
            path.addRoundedRect(QRectF(1.0, 1.0, sz.width() - 2.0, sz.height() - 2.0), 7.0, 7.0);
            KWindowEffects::enableBlurBehind(win, true,
                QRegion(path.toFillPolygon().toPolygon(), Qt::WindingFill));
        } else {
            KWindowEffects::enableBlurBehind(win, false);
        }
    }

    bool eventFilter(QObject *object, QEvent *event) override
    {
        auto *menu = qobject_cast<QMenu *>(object);
        if (menu && qApp) {
            const bool panelMenu = isPanelMenu(menu);
            if ((event->type() == QEvent::Polish || event->type() == QEvent::PolishRequest
                 || event->type() == QEvent::WinIdChange || event->type() == QEvent::PlatformSurface
                 || event->type() == QEvent::ShowToParent)
                && (m_layout.ownsMenu(menu) || panelMenu)) {
                // Install DesktopMenuStyle before Qt invokes QStyle::polish(menu) or
                // show_sys() maps the Wayland xdg_popup so Kvantum never attaches its
                // inset BlurHelper filter or stale margins.
                syncMenuAppearance(menu, panelMenu);
                if (panelMenu && event->type() == QEvent::ShowToParent) {
                    menu->adjustSize();
                }
                if (QWindow *win = menu->windowHandle()) {
                    ensureAlphaFormatBeforeCreate(win);
                    updateMenuBlur(menu, false);
                }
            } else if (event->type() == QEvent::Hide) {
                DesktopMenuLayout::restoreAppearance(menu);
            } else if ((event->type() == QEvent::Show || event->type() == QEvent::Resize
                        || event->type() == QEvent::Expose)
                       && (m_layout.ownsMenu(menu) || panelMenu)) {
                if (event->type() == QEvent::Show) {
                    syncMenuAppearance(menu, panelMenu);
                    if (panelMenu) {
                        menu->adjustSize();
                    }
                }
                updateMenuBlur(menu, true);
                QPointer<QMenu> guarded(menu);
                for (const int delayMs : {0, 32}) {
                    QTimer::singleShot(delayMs, menu, [guarded]() {
                        updateMenuBlur(guarded.data(), true);
                    });
                }
            }
        }
        return Plasma::ContainmentActions::eventFilter(object, event);
    }
private:
    bool terminalAvailable() const
    {
        if (!KAuthorized::authorizeAction(QStringLiteral("shell_access"))) return false;
        const KConfig globalConfig(QStringLiteral("kdeglobals"), KConfig::CascadeConfig);
        const KConfigGroup general(&globalConfig, QStringLiteral("General"));
        const QString serviceId = general.readEntry("TerminalService", QString()).trimmed();
        if (!serviceId.isEmpty() && KService::serviceByStorageId(serviceId)) return true;
        const QString configured = general.readEntry("TerminalApplication", QStringLiteral("konsole")).trimmed();
        if (!configured.isEmpty()) {
            const QString binary = QFileInfo(configured).isExecutable()
                ? configured
                : configured.section(QLatin1Char(' '), 0, 0);
            if (!binary.isEmpty()
                && (QFileInfo(binary).isExecutable() || !QStandardPaths::findExecutable(binary).isEmpty())) {
                return true;
            }
        }
        return !QStandardPaths::findExecutable(QStringLiteral("konsole")).isEmpty()
            || !QStandardPaths::findExecutable(QStringLiteral("xterm")).isEmpty();
    }
    QString desktopWorkingDirectory()
    {
        if (auto *desktop = containment()) {
            const QString rawUrl = desktop->config().group(QStringLiteral("General"))
                                       .readEntry("url", QStringLiteral("desktop:/")).trimmed();
            if (!rawUrl.isEmpty() && rawUrl != QLatin1String("desktop:/")) {
                const QUrl url = QUrl::fromUserInput(rawUrl);
                if (url.isLocalFile()) {
                    const QString local = url.toLocalFile();
                    if (QFileInfo(local).isDir()) return local;
                }
            }
        }
        const QString desktopDir = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
        if (!desktopDir.isEmpty() && QFileInfo(desktopDir).isDir()) return desktopDir;
        return QDir::homePath();
    }
    void launchDesktopTerminal()
    {
        if (!terminalAvailable()) return;
        auto *job = new KTerminalLauncherJob(QString());
        job->setWorkingDirectory(desktopWorkingDirectory());
        job->start();
    }

    std::unique_ptr<Plasma::ContainmentActions> m_native;
    DesktopMenuLayout m_layout;
    QAction m_openTerminal;
};

K_PLUGIN_CLASS_WITH_JSON(NativeDesktopMenu, "metadata.json")
#include "nativecontextmenu.moc"

// SPDX-License-Identifier: GPL-3.0-or-later
// Private input adapter for the existing Windows Modern session lock screen.
#include <QCoreApplication>
#include <QEvent>
#include <QGuiApplication>
#include <QKeyEvent>
#include <QQmlExtensionPlugin>
#include <QQuickItem>
#include <QQuickWindow>
#include <QtQml/qqml.h>

class EscapeReleaseGuard : public QQuickItem
{
    Q_OBJECT

public:
    explicit EscapeReleaseGuard(QQuickItem *parent = nullptr)
        : QQuickItem(parent)
    {
        // Qt invokes the newest application filter first. UnlockApp
        // installed its DPMS filter before loading the lock view.
        if (auto *app = QCoreApplication::instance())
            app->installEventFilter(this);
    }

    ~EscapeReleaseGuard() override
    {
        if (auto *app = QCoreApplication::instance())
            app->removeEventFilter(this);
    }

protected:
    bool eventFilter(QObject *watched, QEvent *event) override
    {
        if (event->type() != QEvent::KeyRelease)
            return false;
        const auto *key = static_cast<QKeyEvent *>(event);
        if (key->key() != Qt::Key_Escape)
            return false;

        // Filter only the owning visible lock view. KeyPress still reaches
        // QML and Popup.CloseOnEscape. Never access the authenticator.
        auto *lockWindow = window();
        if (!lockWindow || !lockWindow->isVisible())
            return false;
        const auto *item = qobject_cast<QQuickItem *>(watched);
        const bool belongsToLockView = watched == lockWindow
            || (item && item->window() == lockWindow)
            || (watched == QCoreApplication::instance()
                && QGuiApplication::focusWindow() == lockWindow);
        if (!belongsToLockView)
            return false;
        event->accept();
        return true;
    }
};

class LockEscapePlugin final : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)

public:
    void registerTypes(const char *uri) override
    {
        qmlRegisterType<EscapeReleaseGuard>(uri, 1, 0, "EscapeReleaseGuard");
    }
};

#include "escape-release-guard.moc"

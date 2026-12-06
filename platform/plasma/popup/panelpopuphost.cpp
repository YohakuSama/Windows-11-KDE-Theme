// SPDX-License-Identifier: GPL-2.0-or-later
#include "panelpopuphost.h"

#include <QVariant>

#include <Plasma/Applet>
#include <Plasma/Containment>
#include <Plasma/Corona>

using namespace Qt::StringLiterals;

namespace
{
constexpr auto kPanelActionName = "windowsModernPanelPopups";
constexpr auto kShellManagerName = "windowsModernPanelPopupManager";

bool isPanelContainment(const Plasma::Containment *containment)
{
    if (!containment)
        return false;
    const auto type = containment->containmentType();
    return type == Plasma::Containment::Panel || type == Plasma::Containment::CustomPanel;
}

void attachContainmentHost(Plasma::Containment *containment)
{
    if (isPanelContainment(containment))
        PanelPopupHost::ensureForPanel(containment);
}
}

PanelPopupHost::PanelPopupHost(QObject *parent)
    : QAction(parent)
{
    setObjectName(QString::fromLatin1(kPanelActionName));
    setVisible(false);
    connect(&m_popupEffects, &PopupEffects::preferencesChanged,
            this, &PanelPopupHost::popupBlurPreferencesChanged, Qt::UniqueConnection);
    m_popupEffects.startMonitoring();

    if (auto *applet = qobject_cast<Plasma::Applet *>(parent)) {
        connect(applet, &Plasma::Applet::destroyedChanged, this, [this](bool destroyed) {
            if (destroyed)
                m_popupController.dismissAllPopups();
        });
    }
}

Plasma::Containment *PanelPopupHost::panelForApplet(Plasma::Applet *applet)
{
    if (!applet)
        return nullptr;
    if (auto *own = applet->containment(); isPanelContainment(own))
        return own;
    if (auto *parentContainment = qobject_cast<Plasma::Containment *>(applet->parent());
        isPanelContainment(parentContainment)) {
        return parentContainment;
    }
    Plasma::Corona *shell = nullptr;
    if (auto *asContainment = qobject_cast<Plasma::Containment *>(applet))
        shell = asContainment->corona();
    else if (applet->containment())
        shell = applet->containment()->corona();
    if (shell) {
        for (auto *candidate : shell->containments()) {
            if (isPanelContainment(candidate) && candidate->applets().contains(applet))
                return candidate;
        }
    }
    return nullptr;
}

QAction *PanelPopupHost::ensureForPanel(Plasma::Containment *panel)
{
    if (!isPanelContainment(panel))
        return nullptr;
    const QString actionName = QString::fromLatin1(kPanelActionName);
    if (auto *existing = panel->internalAction(actionName))
        return existing;
    auto *host = new PanelPopupHost(panel);
    panel->setInternalAction(actionName, host);
    // A panel added mid-session observes the existing clock-owned timer.
    if (auto *shell = panel->corona()) {
        for (auto *other : shell->containments()) {
            if (other == panel || !isPanelContainment(other))
                continue;
            if (auto *existing = other->internalAction(actionName)) {
                if (auto *session = existing->property("activeFocusSession").value<QObject *>()) {
                    host->updateFocusSession(session, true);
                    break;
                }
            }
        }
    }
    return host;
}

void PanelPopupHost::installForShell(Plasma::Corona *shell)
{
    if (!shell)
        return;
    const QString managerName = QString::fromLatin1(kShellManagerName);
    if (shell->findChild<QObject *>(managerName, Qt::FindDirectChildrenOnly)) {
        for (auto *containment : shell->containments())
            attachContainmentHost(containment);
        return;
    }

    auto *manager = new QObject(shell);
    manager->setObjectName(managerName);

    auto observeContainment = [manager](Plasma::Containment *containment) {
        if (!containment)
            return;
        attachContainmentHost(containment);
        QObject::connect(containment, &Plasma::Containment::containmentTypeChanged,
                         manager, [containment] { attachContainmentHost(containment); });
    };

    for (auto *containment : shell->containments())
        observeContainment(containment);
    QObject::connect(shell, &Plasma::Corona::containmentAdded, manager, observeContainment);
}

void PanelPopupHost::updateFocusSession(QObject *session, bool active)
{
    if (!session || (!active && m_focusSession.data() != session))
        return;
    QObject *next = active ? session : nullptr;
    if (m_focusSession.data() == next)
        return;
    QObject::disconnect(m_focusSessionDestroyed);
    m_focusSession = next;
    if (next) {
        m_focusSessionDestroyed = connect(next, &QObject::destroyed, this, [this]() {
            m_focusSession.clear();
            Q_EMIT activeFocusSessionChanged();
        });
    }
    Q_EMIT activeFocusSessionChanged();
}

void PanelPopupHost::publishFocusSession(QObject *session, bool active)
{
    updateFocusSession(session, active);
    auto *panel = qobject_cast<Plasma::Containment *>(parent());
    if (!panel || !panel->corona())
        return;
    for (auto *other : panel->corona()->containments()) {
        if (other == panel || !isPanelContainment(other))
            continue;
        if (auto *host = other->internalAction(QString::fromLatin1(kPanelActionName))) {
            // Hosts may have been created by either native panel applet.
            // Use their shared meta-object API rather than a cross-plugin cast.
            QMetaObject::invokeMethod(host, "updateFocusSession", Qt::DirectConnection,
                                      Q_ARG(QObject *, session), Q_ARG(bool, active));
        }
    }
}

void PanelPopupHost::prepareShellPopup(const QString &role, QWindow *window)
{
    m_popupController.prepareShellPopup(role, window);
}

void PanelPopupHost::restoreShellPopupFocus()
{
    m_popupController.restoreShellPopupFocus();
}

void PanelPopupHost::dismissAllPopups()
{
    m_popupController.dismissAllPopups();
}

void PanelPopupHost::setPanelPopupSlide(QQuickItem *content, int plasmaLocation, int offset)
{
    m_popupEffects.setPanelPopupSlide(content, plasmaLocation, offset);
}

void PanelPopupHost::setNotificationPopupSlide(QQuickItem *content, int offset, bool leftEdge)
{
    m_popupEffects.setNotificationPopupSlide(content, offset, leftEdge);
}

bool PanelPopupHost::setSplitPopupBlur(QQuickItem *content, QQuickItem *first, QQuickItem *second,
                                       qreal radius, bool enabled)
{
    return m_popupEffects.setSplitPopupBlur(content, first, second, radius, enabled);
}

bool PanelPopupHost::setPopupCardsBlur(QQuickItem *content, const QVariantList &cards,
                                       qreal radius, bool enabled)
{
    return m_popupEffects.setPopupCardsBlur(content, cards, radius, enabled);
}

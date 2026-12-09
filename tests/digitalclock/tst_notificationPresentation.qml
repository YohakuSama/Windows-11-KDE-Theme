// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import QtQml.Models
import "../../plasma/applets/org.kde.windowsmodern.digitalclock/contents/ui/code/notificationPresentation.js" as Policy

TestCase {
    name: "NotificationTaskbarVisibility"

    ListModel {
        id: sourceNotifications
        ListElement { notificationId: 101 }
        ListElement { notificationId: 102 }
        ListElement { notificationId: 103 }
    }

    DelegateModel {
        id: reorderedNotifications
        model: sourceNotifications
        delegate: Item {}
    }

    function test_reorderedSourceRows() {
        tryCompare(reorderedNotifications.items, "count", 3);
        reorderedNotifications.items.move(2, 0, 1);
        try {
            const first = reorderedNotifications.items.get(0).model;
            const second = reorderedNotifications.items.get(1).model;
            compare(first.notificationId, 103);
            compare(Policy.sourceRow(first, sourceNotifications.count), 2);
            compare(second.notificationId, 101);
            compare(Policy.sourceRow(second, sourceNotifications.count), 0);
            compare(Policy.sourceRow(null, sourceNotifications.count), -1);
            compare(Policy.sourceRow({index: -1}, sourceNotifications.count), -1);
            compare(Policy.sourceRow({index: 3}, sourceNotifications.count), -1);
        } finally {
            reorderedNotifications.items.move(0, 2, 1);
        }
    }

    function test_state_data() {
        return [
            { tag: "empty", configured:true, horizontal:true, available:true, count:0, dnd:false, visible:false },
            { tag: "one", configured:true, horizontal:true, available:true, count:1, dnd:false, visible:true },
            { tag: "history", configured:true, horizontal:true, available:true, count:8, dnd:false, visible:true },
            { tag: "dndEmpty", configured:true, horizontal:true, available:true, count:0, dnd:true, visible:true },
            { tag: "dndHistory", configured:true, horizontal:true, available:true, count:3, dnd:true, visible:true },
            { tag: "disabled", configured:false, horizontal:true, available:true, count:5, dnd:true, visible:false },
            { tag: "vertical", configured:true, horizontal:false, available:true, count:5, dnd:true, visible:false },
            { tag: "unavailable", configured:true, horizontal:true, available:false, count:5, dnd:true, visible:false }
        ];
    }
    function test_state(row) {
        compare(Policy.showBell(row.configured, row.horizontal, row.available, row.count, row.dnd), row.visible);
    }
    function test_panelGlyph() {
        const dndOutline = "notifications-disabled-symbolic";
        const dndFilled = "wm-notification-snooze-filled-symbolic";
        const bellFilled = "notification-active-symbolic";
        const bellOutline = "notification-inactive-symbolic";
        compare(Policy.panelBellIcon(0, true, true), dndOutline);
        compare(Policy.panelBellIcon(2, true, true), dndFilled);
        compare(Policy.panelBellIcon(2, true, false), dndOutline);
        compare(Policy.panelBellIcon(1, false, true), bellFilled);
        compare(Policy.panelBellIcon(0, false, true), bellOutline);
    }
    function test_notificationCountUsesStableSourceCounters_data() {
        return [
            { tag: "first-active", active: 1, expired: 0, expected: 1 },
            { tag: "first-expired", active: 0, expired: 1, expected: 1 },
            { tag: "mixed-history", active: 2, expired: 3, expected: 5 },
            { tag: "empty", active: 0, expired: 0, expected: 0 },
            { tag: "invalid-counter", active: NaN, expired: 2, expected: 2 }
        ];
    }
    function test_notificationCountUsesStableSourceCounters(row) {
        compare(Policy.notificationCount(row.active, row.expired), row.expected);
    }

    function test_transition() {
        compare(Policy.showBell(true, true, true, 0, false), false);
        compare(Policy.showBell(true, true, true, 1, false), true);
        compare(Policy.showBell(true, true, true, 0, false), false);
        compare(Policy.showBell(true, true, true, 0, true), true);
        compare(Policy.showBell(true, true, true, 0, false), false);
    }

    function test_notificationIdentityAndRevision() {
        verify(Policy.sameId("job-1", "job-1"));
        verify(!Policy.sameId("job-1", "job-2"));
        verify(Policy.sameId(42, "42"));
        verify(!Policy.sameId(null, 0));
        compare(Policy.revisionTimestamp(new Date(1000), undefined), 1000);
        compare(Policy.revisionTimestamp(new Date(1000), new Date(2000)), 2000);
        compare(Policy.revisionTimestamp(new Date(NaN), new Date(NaN)), 0);
    }

    function test_queueTimeout() {
        compare(Policy.toastDuration(30000, false, 5000, false), 30000);
        compare(Policy.toastDuration(30000, false, 5000, true), 5000);
        compare(Policy.toastDuration(2000, false, 5000, true), 2000);
        compare(Policy.toastDuration(0, true, 5000, true), 5000);
        compare(Policy.toastDuration(-1, false, 1000, false), 1000);
    }

    function test_toastTimerPolicy_data() {
        return [
            { tag: "visible-toast", dialog:true, ready:true, job:false, resident:false, timeout:-1, hover:false, menu:false, reply:false, expected:true },
            { tag: "notification-center-open", dialog:false, ready:false, job:false, resident:false, timeout:-1, hover:false, menu:false, reply:false, expected:false },
            { tag: "panel-anchor-not-ready", dialog:false, ready:false, job:false, resident:false, timeout:-1, hover:false, menu:false, reply:false, expected:false },
            { tag: "persistent-notification", dialog:true, ready:true, job:false, resident:false, timeout:0, hover:false, menu:false, reply:false, expected:false },
            { tag: "running-job", dialog:true, ready:true, job:true, resident:false, timeout:-1, hover:false, menu:false, reply:false, expected:false },
            { tag: "resident-notification", dialog:true, ready:true, job:false, resident:true, timeout:-1, hover:false, menu:false, reply:false, expected:false },
            { tag: "queued-behind-persistent", dialog:true, ready:true, job:false, resident:false, timeout:0, hover:false, menu:false, reply:false, waiting:true, expected:true },
            { tag: "queued-behind-job", dialog:true, ready:true, job:true, resident:false, timeout:-1, hover:false, menu:false, reply:false, waiting:true, expected:true },
            { tag: "queued-behind-resident", dialog:true, ready:true, job:false, resident:true, timeout:-1, hover:false, menu:false, reply:false, waiting:true, expected:true },
            { tag: "queued-but-interacting", dialog:true, ready:true, job:true, resident:false, timeout:-1, hover:true, menu:false, reply:false, waiting:true, expected:false },
            { tag: "hovered-toast", dialog:true, ready:true, job:false, resident:false, timeout:-1, hover:true, menu:false, reply:false, expected:false },
            { tag: "open-action-menu", dialog:true, ready:true, job:false, resident:false, timeout:-1, hover:false, menu:true, reply:false, expected:false },
            { tag: "reply-focused", dialog:true, ready:true, job:false, resident:false, timeout:-1, hover:false, menu:false, reply:true, expected:false }
        ];
    }
    function test_toastTimerPolicy(row) {
        compare(Policy.shouldRunToastTimer(
            row.dialog, row.ready, row.job, row.resident, row.timeout,
            row.hover, row.menu, row.reply, row.waiting), row.expected);
    }

    function test_centerDoesNotAbsorbNotificationsMissingFromHistory() {
        verify(Policy.historyCanReplaceBanner(false, false, "chat", true, "", false, [], []));
        verify(Policy.historyCanReplaceBanner(false, true, "chat", true, "", true, [], []));
        verify(!Policy.historyCanReplaceBanner(true, false, "chat", true, "", true, [], []));
        verify(!Policy.historyCanReplaceBanner(false, true, "chat", true, "", false, [], []));
        verify(!Policy.historyCanReplaceBanner(false, false, "chat", true, "", true, ["chat"], []));
        verify(!Policy.historyCanReplaceBanner(false, false, "", false, "", true, ["@other"], []));
        verify(!Policy.historyCanReplaceBanner(false, false, "", true, "chat-service", true, [], ["chat-service"]));
    }

}

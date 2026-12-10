/*
    SPDX-FileCopyrightText: 2012-2013 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2024 Nate Graham <nate@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.windowsmodern.icontasks as TaskManagerApplet
import "code/JumpListPolicy.js" as JumpListPolicy
import "controlMetrics.js" as ControlMetrics
import "taskbarGeometry.js" as TaskbarGeometry
import org.kde.plasma.plasmoid

import org.kde.taskmanager as TaskManager

FloatingToolTipArea {
    id: task

    activeFocusOnTab: true

    // To achieve a bottom-to-top layout on vertical panels, the task manager
    // is rotated by 180 degrees(see main.qml). This makes the tasks rotated,
    // so un-rotate them here to fix that.
    rotation: Plasmoid.configuration.reverseMode && Plasmoid.formFactor === PlasmaCore.Types.Vertical ? 180 : 0

    implicitHeight: inPopup
                    ? TaskManagerApplet.LayoutMetrics.preferredHeightInPopup(task.layoutInputs)
                    : (tasksRoot.vertical
                        ? TaskManagerApplet.LayoutMetrics.preferredMinHeight()
                        : Math.max(tasksRoot.height / Math.max(1, task.layoutInputs.maxStripes),
                             TaskManagerApplet.LayoutMetrics.preferredMinHeight()))
    implicitWidth: tasksRoot.vertical
        ? Math.max(TaskManagerApplet.LayoutMetrics.preferredMinWidth(task.layoutInputs), Math.min(TaskManagerApplet.LayoutMetrics.preferredMaxWidth(task.layoutInputs), tasksRoot.width / Math.max(1, task.layoutInputs.maxStripes)))
        : 0

    Layout.fillWidth: true
    Layout.fillHeight: !inPopup
    Layout.maximumWidth: tasksRoot.vertical
        ? -1
        : ((!inPopup && model.IsLauncher && !tasksRoot.iconsOnly) ? tasksRoot.height / Math.max(1, task.tasksRoot.taskList.rows) : TaskManagerApplet.LayoutMetrics.preferredMaxWidth(task.layoutInputs))
    Layout.maximumHeight: tasksRoot.vertical ? TaskManagerApplet.LayoutMetrics.preferredMaxHeight(task.layoutInputs) : -1

    required property var model
    required property int index
    required property /*main.qml*/ Item tasksRoot
    property TaskList hostTaskList: null
    readonly property QtObject layoutInputs: tasksRoot.layoutInputs
    readonly property var tasksModel: tasksRoot.tasksModel
    property int groupParentIndex: -1

    readonly property int pid: model.AppPid
    readonly property string appName: model.AppName
    readonly property string appId: model.AppId.replace(/\.desktop/, '')
    readonly property bool isIcon: tasksRoot.iconsOnly || model.IsLauncher
    property bool toolTipOpen: false
    property bool inPopup: false
    property bool isWindow: model.IsWindow
    property int childCount: model.ChildCount
    property int previousChildCount: 0
    property alias labelText: label.text
    property QtObject contextMenu: null
    readonly property bool smartLauncherEnabled: !inPopup
    property QtObject smartLauncherItem: null

    property Item audioStreamIcon: null
    property var audioStreams: []
    property bool delayAudioStreamIndicator: false
    property bool completed: false
    readonly property bool audioIndicatorsEnabled: Plasmoid.configuration.indicateAudioStreams
    readonly property bool tooltipControlsEnabled: Plasmoid.configuration.tooltipControls
    readonly property bool hasAudioStream: audioStreams.length > 0
    readonly property bool playingAudio: hasAudioStream && audioStreams.some(item => !item.corked)
    readonly property bool muted: hasAudioStream && audioStreams.every(item => item.muted)

    readonly property bool highlighted: (inPopup && activeFocus) || (!inPopup && containsMouse)
        || (task.contextMenu && task.contextMenu.status === PlasmaExtras.Menu.Open)
        || (!!tasksRoot.groupDialog && tasksRoot.groupDialog.visualParent === task)

    readonly property bool hasWindowPreview: !!model.IsWindow || !!model.IsGroupParent
    readonly property rect panelScreenRect: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Plasmoid.screenGeometry
    readonly property real effectiveScreenWidth: panelScreenRect.width > 0
        ? panelScreenRect.width
        : (Window.window?.screen?.width ?? 1920)
    readonly property int groupWinCount: Math.max(childCount, model.WinIdList ? model.WinIdList.length : 0)
    readonly property bool groupExceedsThumbnailCapacity: Boolean(model?.IsGroupParent)
        && !tasksRoot.vertical
        && groupWinCount > 1
        && (groupWinCount * (Kirigami.Units.gridUnit * 6 + 8) > effectiveScreenWidth * 0.9)

    function toggleOverflowGroupDialog(): bool {
        if (!task.groupExceedsThumbnailCapacity || Plasmoid.configuration.groupedTaskVisualization !== 1)
            return false;
        task.hideImmediately();
        if (task.tasksRoot.toolTipOpenedByClick)
            task.tasksRoot.toolTipOpenedByClick = null;
        if (task.tasksRoot.groupDialog && task.tasksRoot.groupDialog.visualParent === task) {
            task.tasksRoot.groupDialog.visible = false;
        } else {
            if (task.tasksRoot.groupDialog)
                task.tasksRoot.groupDialog.visible = false;
            TaskManagerApplet.TaskTools.createGroupDialog(task, task.tasksRoot);
        }
        return true;
    }
    // An inactive pinned application still has a name tooltip. It does
    // not own a window preview or an interactive close button.
    active: !inPopup && !tasksRoot.groupDialog && task.contextMenu?.status !== PlasmaExtras.Menu.Open
        && (hasWindowPreview || !!model.IsLauncher)
    interactive: hasWindowPreview
    location: Plasmoid.location
    // Keep an independent gap above the task hit target, in logical px.
    margin: TaskbarGeometry.taskbarToolTipMargin
    mainItem: !Plasmoid.configuration.showToolTips || !hasWindowPreview ? tasksRoot.pinnedAppToolTipDelegate : tasksRoot.openWindowToolTipDelegate
    onAboutToShow: updateMainItemBindings()

    onXChanged: {
        if (!completed) {
            return;
        }
        if (oldX < 0) {
            oldX = x;
            return;
        }
        moveAnim.x = oldX - x + translateTransform.x;
        moveAnim.y = translateTransform.y;
        oldX = x;
        moveAnim.restart();
    }
    onYChanged: {
        if (!completed) {
            return;
        }
        if (oldY < 0) {
            oldY = y;
            return;
        }
        moveAnim.y = oldY - y + translateTransform.y;
        moveAnim.x = translateTransform.x;
        oldY = y;
        moveAnim.restart();
    }

    property real oldX: -1
    property real oldY: -1
    SequentialAnimation {
        id: moveAnim
        property real x
        property real y
        onRunningChanged: {
            if (!task.hostTaskList) {
                return;
            }
            if (running) {
                ++task.hostTaskList.animationsRunning;
            } else {
                --task.hostTaskList.animationsRunning;
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: translateTransform
                properties: "x"
                from: moveAnim.x
                to: 0
                easing.type: Easing.OutQuad
                duration: Kirigami.Units.longDuration
            }
            NumberAnimation {
                target: translateTransform
                properties: "y"
                from: moveAnim.y
                to: 0
                easing.type: Easing.OutQuad
                duration: Kirigami.Units.longDuration
            }
        }
    }
    transform: Translate {
        id: translateTransform
    }

    Accessible.name: model.display
    Accessible.description: {
        if (!model.display) {
            return "";
        }

        if (model.IsLauncher) {
            return i18nc("@info:usagetip %1 application name", "Launch %1", model.display)
        }

        let smartLauncherDescription = "";
        if (iconBox.active) {
            smartLauncherDescription += i18ncp("@info:tooltip", "There is %1 new message.", "There are %1 new messages.", task.smartLauncherItem.count);
        }

        if (model.IsGroupParent) {
            switch (Plasmoid.configuration.groupedTaskVisualization) {
            case 0:
                break; // Use the default description
            case 1: {
                return `${i18nc("@info:usagetip %1 task name", "Show Task tooltip for %1", model.display)}; ${smartLauncherDescription}`;
            }
            case 2: {
                if (task.tasksRoot.windowViewAvailable) {
                    return `${i18nc("@info:usagetip %1 task name", "Show windows side by side for %1", model.display)}; ${smartLauncherDescription}`;
                }
                // fallthrough
            }
            default:
                return `${i18nc("@info:usagetip %1 task name", "Open textual list of windows for %1", model.display)}; ${smartLauncherDescription}`;
            }
        }

        return `${i18nc("@info:usagetip %1 task name", "Activate %1", model.display)}; ${smartLauncherDescription}`;
    }
    Accessible.role: Accessible.Button
    Accessible.onPressAction: leftTapHandler.leftClick()

    onToolTipVisibleChanged: toolTipVisible => {
        task.toolTipOpen = toolTipVisible;
        if (!toolTipVisible) {
            tasksRoot.cancelHighlightWindows();
            if (tasksRoot.toolTipOpenedByClick === task)
                tasksRoot.toolTipOpenedByClick = null;
            if (tasksRoot.toolTipAreaItem === task)
                tasksRoot.toolTipAreaItem = null;
        } else {
            tasksRoot.toolTipAreaItem = task;
        }
    }

    onContainsMouseChanged: {
        if (containsMouse) {
            // Upstream moves keyboard focus to the hovered task; while the
            // user types in another window that pulls the keyboard into the
            // panel (#14). Only follow the pointer when the panel already
            // has the keyboard, i.e. during keyboard navigation of tasks.
            if (task.Window.active) {
                task.forceActiveFocus(Qt.MouseFocusReason);
            }
            // Bind the shared delegate only on aboutToShow, not on
            // entering an unrelated task while another popup is visible.
        } else if (tasksRoot.toolTipOpenedByClick === task) {
            tasksRoot.toolTipOpenedByClick = null;
        }
    }

    onHighlightedChanged: {
        // ensure it doesn't get stuck with a window highlighted
        tasksRoot.cancelHighlightWindows();
    }

    onPidChanged: updateAudioStreams({delay: false})
    onAppNameChanged: updateAudioStreams({delay: false})

    onIsWindowChanged: {
        if (model.IsWindow) {
            task.tasksRoot.scheduleGeometryPublish(task);
            updateAudioStreams({delay: false});
        }
    }

    onChildCountChanged: {
        if (TaskManagerApplet.TaskTools.taskManagerInstanceCount < 2 && childCount > previousChildCount) {
            tasksModel.requestPublishDelegateGeometry(modelIndex(), task.tasksRoot.backend.globalRect(task), task);
        }

        previousChildCount = childCount;
    }

    onIndexChanged: {
        hideToolTip();

        if (!inPopup && !tasksRoot.vertical
                && !Plasmoid.configuration.separateLaunchers) {
            tasksRoot.requestLayout();
        }
    }

    onSmartLauncherEnabledChanged: {
        if (smartLauncherEnabled && !smartLauncherItem) {
            const component = Qt.createComponent("plasma.applet.org.kde.windowsmodern.icontasks", "SmartLauncherItem");
            const smartLauncher = component.createObject(task);
            component.destroy();

            smartLauncher.launcherUrl = Qt.binding(() => model.LauncherUrlWithoutIcon);

            smartLauncherItem = smartLauncher;
        }
    }

    onHasAudioStreamChanged: {
        const audioStreamIconActive = hasAudioStream && audioIndicatorsEnabled;
        if (!audioStreamIconActive) {
            if (audioStreamIcon !== null) {
                audioStreamIcon.destroy();
                audioStreamIcon = null;
            }
            return;
        }
        // Create item on demand instead of using Loader to reduce memory consumption,
        // because only a few applications have audio streams.
        const component = Qt.createComponent("AudioStream.qml");
        audioStreamIcon = component.createObject(task, {
            taskItem: task, taskIconBox: iconBox, taskTile: frame
        });
        component.destroy();
    }
    onAudioIndicatorsEnabledChanged: task.hasAudioStreamChanged()

    Keys.onMenuPressed: event => task.scheduleContextMenu(event.modifiers)
    Keys.onReturnPressed: event => {
        if (!(event.modifiers & Qt.ShiftModifier) && task.toggleOverflowGroupDialog())
            return;
        TaskManagerApplet.TaskTools.activateTask(modelIndex(), model, event.modifiers, task, Plasmoid, tasksRoot, tasksRoot.windowViewAvailable);
    }
    Keys.onEnterPressed: event => Keys.returnPressed(event);
    Keys.onSpacePressed: event => Keys.returnPressed(event);
    Keys.onUpPressed: event => Keys.leftPressed(event)
    Keys.onDownPressed: event => Keys.rightPressed(event)
    Keys.onLeftPressed: event => {
        if (!inPopup && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
            const delta = (!task.tasksRoot.vertical && task.hostTaskList?.LayoutMirroring.enabled) ? 1 : -1;
            const targetIndex = task.index + delta;
            if (targetIndex >= 0 && targetIndex < tasksModel.count) {
                tasksModel.move(task.index, targetIndex);
            }
        } else {
            event.accepted = false;
        }
    }
    Keys.onRightPressed: event => {
        if (!inPopup && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
            const delta = (!task.tasksRoot.vertical && task.hostTaskList?.LayoutMirroring.enabled) ? -1 : 1;
            const targetIndex = task.index + delta;
            if (targetIndex >= 0 && targetIndex < tasksModel.count) {
                tasksModel.move(task.index, targetIndex);
            }
        } else {
            event.accepted = false;
        }
    }

    function modelIndex(): /*QModelIndex*/ var {
        return inPopup
            ? tasksModel.makeModelIndex(groupParentIndex, index)
            : tasksModel.makeModelIndex(index);
    }

    function showContextMenu(args: var): void {
        task.hideImmediately();
        contextMenu = tasksRoot.createContextMenu(task, modelIndex(), args) as ContextMenu;
        if (contextMenu)
            contextMenu.show();
    }

    function scheduleContextMenu(modifiers: int): void {
        contextMenuTimer.advanced = JumpListPolicy.expandedFromModifiers(modifiers, Qt.ShiftModifier);
        contextMenuTimer.restart();
    }

    function updateAudioStreams(args: var): void {
        if (args) {
            // When the task just appeared (e.g. virtual desktop switch), show the audio indicator
            // right away. Only when audio streams change during the lifetime of this task, delay
            // showing that to avoid distraction.
            delayAudioStreamIndicator = !!args.delay;
        }

        var pa = task.tasksRoot.audioModel;
        if (!pa || !task.isWindow) {
            task.audioStreams = [];
            return;
        }

        // Check appid first for app using portal
        // https://docs.pipewire.org/page_portal.html
        var streams = pa.streamsForAppId(task.appId);
        if (!streams.length) {
            streams = pa.streamsForPid(model.AppPid);
            if (streams.length) {
                pa.registerPidMatch(model.AppName);
            } else {
                // We only want to fall back to appName matching if we never managed to map
                // a PID to an audio stream window. Otherwise if you have two instances of
                // an application, one playing and the other not, it will look up appName
                // for the non-playing instance and erroneously show an indicator on both.
                if (!pa.hasPidMatch(model.AppName)) {
                    streams = pa.streamsForAppName(model.AppName);
                }
            }
        }

        task.audioStreams = streams;
    }

    function toggleMuted(): void {
        if (muted) {
            task.audioStreams.forEach(item => item.unmute());
        } else {
            task.audioStreams.forEach(item => item.mute());
        }
    }

    // Bind the actual requested owner for hover and keyboard/group activation.
    function updateMainItemBindings(): void {
        if (!mainItem || !active
            || (mainItem.parentTask === this && mainItem.rootIndex?.row === index)) {
            return;
        }

        // Apply all role bindings before constructing a new card. A
        // partially rebound delegate could briefly use another window ID.
        mainItem.blockingUpdates = true;

        mainItem.parentTask = this;
        mainItem.rootIndex = tasksModel.makeModelIndex(index, -1);

        mainItem.appName = Qt.binding(() => model.AppName);
        mainItem.pidParent = Qt.binding(() => model.AppPid);
        mainItem.windows = Qt.binding(() => model.WinIdList ?? []);
        mainItem.isGroup = Qt.binding(() => model.IsGroupParent);
        mainItem.icon = Qt.binding(() => task.tasksRoot.backend.normalizedPanelIcon(
            model.decoration, model.LauncherUrlWithoutIcon, task.tasksRoot.backend.iconThemeRevision));
        mainItem.launcherUrl = Qt.binding(() => model.LauncherUrlWithoutIcon);
        mainItem.isLauncher = Qt.binding(() => model.IsLauncher);
        mainItem.isMinimized = Qt.binding(() => model.IsMinimized);
        mainItem.display = Qt.binding(() => model.display);
        mainItem.genericName = Qt.binding(() => model.GenericName);
        mainItem.virtualDesktops = Qt.binding(() => model.VirtualDesktops);
        mainItem.isOnAllVirtualDesktops = Qt.binding(() => model.IsOnAllVirtualDesktops);
        mainItem.activities = Qt.binding(() => model.Activities);
        // The thumbnail takes the window's shape (ToolTipInstance.thumbnailAspect).
        mainItem.windowGeometry = Qt.binding(() => model.Geometry ?? Qt.rect(0, 0, 0, 0));

        mainItem.smartLauncherCountVisible = Qt.binding(() => !task.tasksRoot.focusSessionActive && (smartLauncherItem?.countVisible ?? false));
        mainItem.smartLauncherCount = Qt.binding(() => mainItem.smartLauncherCountVisible ? (smartLauncherItem?.count ?? 0) : 0);

        mainItem.blockingUpdates = false;
    }

    Connections {
        target: task.tasksRoot.audioModel
        ignoreUnknownSignals: true // Plasma-PA might not be available
        function onStreamsChanged(): void {
            task.updateAudioStreams({delay: true})
        }
    }

    TapHandler {
        id: menuTapHandler
        acceptedButtons: Qt.LeftButton
        acceptedDevices: PointerDevice.TouchScreen | PointerDevice.Stylus
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onLongPressed: {
            // When we're a launcher, there's no window controls, so we can show all
            // places without the menu getting super huge.
            if (task.model.IsLauncher) {
                task.showContextMenu({showAllPlaces: true})
            } else {
                task.showContextMenu();
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        // No gesturePolicy: WithinBounds (as upstream Plasma 6.8 dropped it).
        // Its exclusive grab closed the context menu the moment it opened.
        id: rightMenuTap
        onPressedChanged: if (pressed) task.scheduleContextMenu(rightMenuTap.point.modifiers)
    }

    Timer {
        id: contextMenuTimer
        property bool advanced: false
        interval: 0
        onTriggered: {
            task.showContextMenu({showAllPlaces: !!task.model.IsLauncher, showAdvanced: advanced});
            advanced = false;
        }
    }

    TapHandler {
        id: leftTapHandler
        acceptedButtons: Qt.LeftButton
        onTapped: (eventPoint, button) => leftClick()

        function leftClick(): void {
            if (task.active) {
                task.hideToolTip();
            }
            const wasActiveWindow = Boolean(task.model?.IsWindow) && Boolean(task.model?.IsActive) && !Boolean(task.model?.IsMinimized);
            const wasMinimizedWindow = Boolean(task.model?.IsWindow) && Boolean(task.model?.IsMinimized);
            if (wasActiveWindow) {
                task.triggerIconSettle(2.0);
            } else if (wasMinimizedWindow) {
                task.triggerIconSettle(-2.0);
            }
            if (!(point.modifiers & Qt.ShiftModifier) && task.toggleOverflowGroupDialog()) {
                return;
            }
            TaskManagerApplet.TaskTools.activateTask(modelIndex(), model, point.modifiers, task, Plasmoid, tasksRoot, tasksRoot.windowViewAvailable);
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
        onTapped: (eventPoint, button) => {
            if (button === Qt.MiddleButton) {
                if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.NewInstance) {
                    tasksModel.requestNewInstance(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.Close) {
                    tasksModel.requestClose(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.ToggleMinimized) {
                    tasksModel.requestToggleMinimized(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.ToggleGrouping) {
                    tasksModel.requestToggleGrouping(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.BringToCurrentDesktop) {
                    TaskManagerApplet.TaskTools.foreachChildTask((childIndex) => {
                        tasksModel.requestVirtualDesktops(childIndex, [task.tasksRoot.virtualDesktopInfo.currentDesktopByScreenGeometry(tasksModel.data(childIndex, TaskManager.AbstractTasksModel.ScreenGeometry))]);
                    }, modelIndex(), tasksModel);
                }
            } else if (button === Qt.BackButton || button === Qt.ForwardButton) {
                const playerData = task.tasksRoot.mpris2Source.playerForLauncherUrl(task.model.LauncherUrlWithoutIcon, task.model.AppPid);
                if (playerData) {
                    if (button === Qt.BackButton) {
                        playerData.Previous();
                    } else {
                        playerData.Next();
                    }
                } else {
                    eventPoint.accepted = false;
                }
            }

            task.tasksRoot.cancelHighlightWindows();
        }
    }

    readonly property bool taskPressed: leftTapHandler.pressed || rightMenuTap.pressed || menuTapHandler.pressed
    property real iconAnimScale: 1.0
    property real iconOffsetY: 0.0
    property bool pendingIconSpring: false

    onTaskPressedChanged: {
        if (Kirigami.Units.shortDuration <= 0) {
            taskPressAnim.stop();
            taskSpringAnim.stop();
            taskCancelScaleAnim.stop();
            pendingIconSpring = false;
            iconAnimScale = taskPressed ? 0.84 : 1.0;
            return;
        }
        if (taskPressed) {
            pendingIconSpring = false;
            taskSpringAnim.stop();
            taskCancelScaleAnim.stop();
            taskPressAnim.restart();
        } else if (task.containsMouse || task.highlighted) {
            if (taskPressAnim.running && iconAnimScale > 0.90) {
                pendingIconSpring = true;
            } else {
                taskPressAnim.stop();
                taskCancelScaleAnim.stop();
                taskSpringAnim.restart();
            }
        } else {
            pendingIconSpring = false;
            taskPressAnim.stop();
            taskSpringAnim.stop();
            taskCancelScaleAnim.restart();
        }
    }

    function triggerIconSettle(impulseY: real): void {
        if (Kirigami.Units.shortDuration <= 0 || task.inPopup)
            return;
        taskSettleAnim.stop();
        taskSettleImpulse.to = impulseY;
        taskSettleAnim.restart();
    }

    NumberAnimation {
        id: taskPressAnim
        target: task
        property: "iconAnimScale"
        to: 0.86
        duration: 80
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.16, 0.53, 0.35, 1.0, 1.0, 1.0]
        onFinished: {
            if (task.pendingIconSpring) {
                task.pendingIconSpring = false;
                taskSpringAnim.restart();
            }
        }
    }

    SequentialAnimation {
        id: taskSpringAnim
        NumberAnimation {
            target: task
            property: "iconAnimScale"
            to: 1.025
            duration: 130
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.24, 0.42, 0.32, 1.0, 1.0, 1.0]
        }
        NumberAnimation {
            target: task
            property: "iconAnimScale"
            to: 1.0
            duration: 135
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.35, 0.52, 0.52, 0.99, 1.0, 1.0]
        }
    }

    NumberAnimation {
        id: taskCancelScaleAnim
        target: task
        property: "iconAnimScale"
        to: 1.0
        duration: 120
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: taskSettleAnim
        NumberAnimation {
            id: taskSettleImpulse
            target: task
            property: "iconOffsetY"
            to: -1.5
            duration: 95
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: task
            property: "iconOffsetY"
            to: 0.0
            duration: 175
            easing.type: Easing.OutBack
        }
    }

    readonly property bool darkTaskbar: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor)
        === Kirigami.ColorUtils.Light
    readonly property bool isAttentionState: !task.tasksRoot.focusSessionActive
        && (Boolean(task.model?.IsDemandingAttention)
            || Boolean(task.smartLauncherItem && task.smartLauncherItem.urgent))
    readonly property bool multiWindowStacked: !task.inPopup && task.tasksRoot.iconsOnly
        && Boolean(task.model?.IsGroupParent) && task.childCount > 1
        && (Boolean(task.model?.IsActive) || frame.isHovered)

    // Windows 11 26H2 TaskListButtonResources.xbf MultiWindowElement +
    // BackgroundElementMultiWindowMargin: trailing stacked card shares TaskbarTheme
    // Primary / Secondary / Tertiary / Stroke tokens without exceeding the 40 DIP button slot.
    Rectangle {
        id: multiWindowBackplate
        objectName: "wmTaskMultiWindowBackplate"
        visible: task.multiWindowStacked && width > 4 && height > 4
        readonly property real tileInset: TaskbarGeometry.panelTileInset()
        readonly property real baseTile: Math.max(0, Math.min(frame.width, frame.height) - 2 * tileInset)
        readonly property real stackStep: TaskbarGeometry.multiWindowTrailingInset
        readonly property bool mirroredRow: !task.tasksRoot.vertical && Boolean(task.hostTaskList?.LayoutMirroring.enabled)
        readonly property bool isActiveWin: Boolean(task.model?.IsWindow) && Boolean(task.model?.IsActive)
        x: task.tasksRoot.vertical
            ? frame.x + (frame.width - width) / 2
            : frame.x + (frame.width - baseTile) / 2 + (mirroredRow ? 0 : stackStep)
        y: task.tasksRoot.vertical
            ? frame.y + (frame.height - baseTile) / 2 + stackStep
            : frame.y + (frame.height - height) / 2
        width: Math.max(0, baseTile - (task.tasksRoot.vertical ? 4 : stackStep))
        height: Math.max(0, baseTile - (task.tasksRoot.vertical ? stackStep : 4))
        radius: ControlMetrics.controlCornerRadius
        color: ControlMetrics.taskbarTileFill(
            task.darkTaskbar, isActiveWin, frame.isHovered, task.taskPressed, task.isAttentionState)
        border.width: 1
        border.color: ControlMetrics.taskbarTileStroke(
            task.darkTaskbar, isActiveWin, frame.isHovered, task.taskPressed, task.isAttentionState)
    }

    KSvg.FrameSvgItem {
        id: frame
        opacity: iconBox.panelIconOnly ? 0 : 1

        anchors {
            fill: parent

            topMargin: (!task.tasksRoot.vertical && task.tasksRoot.taskList.rows > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
            bottomMargin: (!task.tasksRoot.vertical && task.tasksRoot.taskList.rows > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
            leftMargin: ((task.inPopup || task.tasksRoot.vertical) && task.tasksRoot.taskList.columns > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
            rightMargin: ((task.inPopup || task.tasksRoot.vertical) && task.tasksRoot.taskList.columns > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
        }

        imagePath: "widgets/tasks"
        property bool isHovered: task.highlighted && Plasmoid.configuration.taskHoverEffect
        property string basePrefix: "normal"
        prefix: isHovered ? TaskManagerApplet.TaskTools.taskPrefixHovered(basePrefix, Plasmoid.location) : TaskManagerApplet.TaskTools.taskPrefix(basePrefix, Plasmoid.location)

        // Avoid repositioning delegate item after dragFinished
        DragHandler {
            id: dragHandler
            grabPermissions: PointerHandler.CanTakeOverFromHandlersOfDifferentType

            function setRequestedInhibitDnd(value: bool): void {
                // This is modifying the value in the panel containment that
                // inhibits accepting drag and drop, so that we don't accidentally
                // drop the task on this panel.
                let item = this;
                while (item.parent) {
                    item = item.parent;
                    if (item.appletRequestsInhibitDnD !== undefined) {
                        item.appletRequestsInhibitDnD = value
                    }
                }
            }

            onActiveChanged: {
                if (active) {
                    icon.grabToImage(result => {
                        if (!dragHandler.active) {
                            // BUG 466675 grabToImage is async, so avoid updating dragSource when active is false
                            return;
                        }
                        setRequestedInhibitDnd(true);
                        const hasMimePayload = model.MimeData !== undefined && model.MimeData !== null;
                        const dragMime = {
                            "text/x-orgkdeplasmataskmanager_taskurl": task.tasksRoot.backend.tryDecodeApplicationsUrl(model.LauncherUrlWithoutIcon).toString(),
                            "application/x-orgkdeplasmataskmanager_taskbuttonitem": hasMimePayload ? model.MimeData : "",
                        };
                        if (model.MimeType && hasMimePayload) {
                            dragMime[model.MimeType] = model.MimeData;
                        }
                        task.tasksRoot.startTaskDrag(task, result.url, dragMime);
                    });
                } else {
                    setRequestedInhibitDnd(false);
                    task.tasksRoot.stopTaskDrag();
                }
            }
        }
    }

    // Genuine Windows 11 26H2 TaskListButton 40x40 DIP tile & animated RunningIndicator pill
    // bound to TaskbarThemeLight.xbf / TaskbarThemeDark.xbf Primary, Secondary, Tertiary, Stroke,
    // RequestingAttentionBrush, and IconPressedOpacity tokens.
    Rectangle {
        id: panelTaskTile
        objectName: "wmTaskPanelTile"
        visible: iconBox.panelIconOnly && width > 4 && height > 4
        readonly property real tileInset: TaskbarGeometry.panelTileInset()
        readonly property real tileExtent: Math.max(0, Math.min(frame.width, frame.height) - 2 * tileInset)
        readonly property real stackShrink: task.multiWindowStacked ? TaskbarGeometry.multiWindowTrailingInset : 0
        readonly property bool mirroredRow: !task.tasksRoot.vertical && Boolean(task.hostTaskList?.LayoutMirroring.enabled)
        readonly property bool isActiveWin: Boolean(task.model?.IsWindow) && Boolean(task.model?.IsActive)
        readonly property bool isHoveredTile: frame.isHovered
        readonly property bool showTileChrome: isActiveWin || isHoveredTile || task.taskPressed || task.isAttentionState
        x: frame.x + (frame.width - tileExtent) / 2 + (!task.tasksRoot.vertical && mirroredRow ? stackShrink : 0)
        y: frame.y + (frame.height - tileExtent) / 2
        width: Math.max(0, tileExtent - (task.tasksRoot.vertical ? 0 : stackShrink))
        height: Math.max(0, tileExtent - (task.tasksRoot.vertical ? stackShrink : 0))
        radius: ControlMetrics.controlCornerRadius
        color: ControlMetrics.taskbarTileFill(
            task.darkTaskbar, isActiveWin, isHoveredTile, task.taskPressed, task.isAttentionState)
        border.width: showTileChrome ? 1 : 0
        border.color: ControlMetrics.taskbarTileStroke(
            task.darkTaskbar, isActiveWin, isHoveredTile, task.taskPressed, task.isAttentionState)

        Behavior on color {
            enabled: Kirigami.Units.shortDuration > 0
            ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
    }

    Rectangle {
        id: runningIndicator
        objectName: "wmTaskRunningIndicator"
        readonly property bool isAttention: task.isAttentionState
        readonly property bool isActiveWin: Boolean(task.model?.IsWindow) && Boolean(task.model?.IsActive)
        readonly property bool isRunningOrStarting: Boolean(task.model?.IsWindow) || Boolean(task.model?.IsStartup)
        readonly property real targetLength: isAttention ? 16
            : (isActiveWin ? (task.taskPressed ? 10 : 16) : (isRunningOrStarting ? 6 : 0))
        property real pillLength: targetLength
        readonly property real pillThickness: 3
        readonly property bool verticalEdge: Plasmoid.location === PlasmaCore.Types.LeftEdge
            || Plasmoid.location === PlasmaCore.Types.RightEdge
        readonly property real tileInset: TaskbarGeometry.panelTileInset()
        readonly property real baseTile: Math.max(0, Math.min(frame.width, frame.height) - 2 * tileInset)
        readonly property real baseX: frame.x + (frame.width - baseTile) / 2
        readonly property real baseY: frame.y + (frame.height - baseTile) / 2

        Behavior on pillLength {
            enabled: Kirigami.Units.shortDuration > 0
            NumberAnimation {
                duration: 165
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 1.0, 0.36, 1.0]
            }
        }

        readonly property bool progressOverlayShowing: !task.inPopup
            && taskProgressOverlayLoader.active
            && taskProgressOverlayLoader.status === Loader.Ready
            && Boolean(taskProgressOverlayLoader.item?.visible)
        visible: iconBox.panelIconOnly && pillLength > 0.5 && panelTaskTile.visible && !progressOverlayShowing
        width: verticalEdge ? pillThickness : pillLength
        height: verticalEdge ? pillLength : pillThickness
        radius: pillThickness / 2
        x: Plasmoid.location === PlasmaCore.Types.LeftEdge
            ? baseX + 1
            : Plasmoid.location === PlasmaCore.Types.RightEdge
            ? baseX + baseTile - width - 1
            : frame.x + (frame.width - width) / 2
        y: Plasmoid.location === PlasmaCore.Types.TopEdge
            ? baseY + 1
            : verticalEdge
            ? frame.y + (frame.height - height) / 2
            : baseY + baseTile - height - 1
        color: ControlMetrics.taskbarRunningIndicatorColor(
            task.darkTaskbar,
            isActiveWin,
            isAttention,
            Kirigami.Theme.focusColor.a > 0 ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor)

        Behavior on color {
            enabled: Kirigami.Units.shortDuration > 0
            ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
    }

    Loader {
        id: taskProgressOverlayLoader

        anchors.fill: frame
        asynchronous: true
        active: Boolean(task.smartLauncherItem && task.smartLauncherItem.progressVisible)

        function syncSource(): void {
            if (!active) {
                source = "";
                return;
            }
            if (item === null && status !== Loader.Loading) {
                setSource("TaskProgressOverlay.qml", {
                    smartLauncherItem: Qt.binding(() => task.smartLauncherItem),
                });
            }
        }

        onActiveChanged: syncSource()
        Component.onCompleted: syncSource()
    }

    Loader {
        id: iconBox

        readonly property bool panelIconOnly: !task.inPopup && task.tasksRoot.iconsOnly
        readonly property real panelIconSize: TaskbarGeometry.iconCanvasSize(task.width, task.height)

        anchors {
            left: parent.left
            leftMargin: adjustMargin(true, parent.width, task.layoutInputs.frameLeft)
            top: iconBox.panelIconOnly ? undefined : parent.top
            verticalCenter: iconBox.panelIconOnly ? parent.verticalCenter : undefined
            topMargin: adjustMargin(false, parent.height, task.layoutInputs.frameTop)
        }

        width: panelIconOnly ? panelIconSize
            : task.inPopup ? Math.max(Kirigami.Units.iconSizes.sizeForLabels, Kirigami.Units.iconSizes.medium)
            : Math.min(task.hostTaskList?.minimumWidth ?? 0, task.height)
        height: panelIconOnly || task.inPopup ? width
            : Math.max(0, parent.height - adjustMargin(false, parent.height, task.layoutInputs.frameTop)
                 - adjustMargin(false, parent.height, task.layoutInputs.frameBottom))

        asynchronous: true
        active: !task.tasksRoot.focusSessionActive && height >= Kirigami.Units.iconSizes.small
                && Boolean(task.smartLauncherItem && task.smartLauncherItem.countVisible)

        function syncSource(): void {
            if (!active) {
                source = "";
                return;
            }
            if (item === null && status !== Loader.Loading) {
                setSource("TaskBadgeOverlay.qml", {
                    taskItem: task,
                    iconItem: icon,
                });
            }
        }

        onActiveChanged: syncSource()
        Component.onCompleted: syncSource()

        function adjustMargin(isVertical: bool, size: real, margin: real): real {
            if (size <= 0) {
                return 0;
            }

            var margins = isVertical ? TaskManagerApplet.LayoutMetrics.horizontalMargins(task.layoutInputs) : TaskManagerApplet.LayoutMetrics.verticalMargins(task.layoutInputs);

            if ((size - margins) < Kirigami.Units.iconSizes.small) {
                return Math.min(size / 2, Math.ceil((margin * (Kirigami.Units.iconSizes.small / size)) / 2));
            }

            return margin;
        }

        Kirigami.Icon {
            id: icon

            anchors.fill: parent
            roundToIconSize: !iconBox.panelIconOnly

            // Windows 11 keeps a hovered app's icon as it is; the hover tile
            // alone shows it. Press shrinks and springs back with settle motion.
            active: false
            enabled: true
            scale: task.iconAnimScale
            opacity: iconBox.panelIconOnly && task.taskPressed
                ? ControlMetrics.taskbarIconPressedOpacity(task.darkTaskbar) : 1.0
            Behavior on opacity {
                enabled: Kirigami.Units.shortDuration > 0
                NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
            }
            transform: Translate {
                y: task.tasksRoot.vertical ? 0 : task.iconOffsetY
                x: task.tasksRoot.vertical ? task.iconOffsetY : 0
            }

            source: iconBox.panelIconOnly
                ? task.tasksRoot.backend.normalizedPanelIcon(
                    task.model.decoration, task.model.LauncherUrlWithoutIcon, task.tasksRoot.backend.iconThemeRevision)
                : (task.tasksRoot.backend.iconThemeRevision >= 0 ? task.model.decoration : task.model.decoration)
        }

        states: [
            // Using a state transition avoids a binding loop between label.visible and
            // the text label margin, which derives from the icon width.
            State {
                name: "standalone"
                when: !label.visible && task.hostTaskList !== null

                AnchorChanges {
                    target: iconBox
                    anchors.left: undefined
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                PropertyChanges {
                    iconBox.anchors.leftMargin: 0
                    iconBox.width: iconBox.panelIconOnly ? iconBox.panelIconSize
                        : Math.max(0, Math.min(task.hostTaskList?.minimumWidth ?? 0, tasksRoot.height)
                        - iconBox.adjustMargin(true, task.width, task.layoutInputs.frameLeft)
                        - iconBox.adjustMargin(true, task.width, task.layoutInputs.frameRight))
                }
            }
        ]

        Loader {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height)
            height: width
            active: task.model.IsStartup && !iconBox.panelIconOnly
            sourceComponent: task.tasksRoot.busyIndicatorComponent
        }
    }

    PlasmaComponents3.Label {
        id: label

        visible: (task.inPopup || !task.tasksRoot.iconsOnly && !task.model.IsLauncher
            && (parent.width - iconBox.height - Kirigami.Units.smallSpacing) >= TaskManagerApplet.LayoutMetrics.spaceRequiredToShowText())

        anchors {
            fill: parent
            leftMargin: task.layoutInputs.frameLeft + iconBox.width + TaskManagerApplet.LayoutMetrics.labelMargin
            topMargin: task.layoutInputs.frameTop
            rightMargin: task.layoutInputs.frameRight + (task.audioStreamIcon !== null && task.audioStreamIcon.visible ? (task.audioStreamIcon.width + TaskManagerApplet.LayoutMetrics.labelMargin) : 0)
            bottomMargin: task.layoutInputs.frameBottom
        }

        wrapMode: (maximumLineCount === 1) ? Text.NoWrap : Text.Wrap
        elide: Text.ElideRight
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        maximumLineCount: Plasmoid.configuration.maxTextLines || undefined

        // The accessible item of this element is only used for debugging
        // purposes, and it will never gain focus (thus it won't interfere
        // with screenreaders).
        Accessible.ignored: !visible
        Accessible.name: parent.Accessible.name + "-labelhint"

        // use State to avoid unnecessary re-evaluation when the label is invisible
        states: State {
            name: "labelVisible"
            when: label.visible

            PropertyChanges {
                label.text: task.model.display
            }
        }
    }

    states: [
        State {
            name: "launcher"
            when: task.model.IsLauncher

            PropertyChanges {
                frame.basePrefix: ""
            }
        },
        State {
            name: "attention"
            when: task.isAttentionState

            PropertyChanges {
                frame.basePrefix: "attention"
            }
        },
        State {
            name: "minimized"
            when: task.model.IsMinimized

            PropertyChanges {
                frame.basePrefix: "minimized"
            }
        },
        State {
            name: "active"
            when: task.model.IsActive

            PropertyChanges {
                frame.basePrefix: "focus"
            }
        }
    ]

    Component.onCompleted: {
        if (!inPopup && model.IsWindow) {
            const component = Qt.createComponent("GroupExpanderOverlay.qml");
            component.createObject(task, {
                taskItem: task,
                taskIconBox: iconBox,
            });
            component.destroy();
            updateAudioStreams({delay: false});
        }

        if (!inPopup && !model.IsWindow) {
            task.tasksRoot.scheduleGeometryPublish(task);
        }
        if (iconBox.panelIconOnly && model.IsStartup && Kirigami.Units.shortDuration > 0) {
            task.iconAnimScale = 0.86;
            taskSpringAnim.restart();
        }
        completed = true;
    }
    Component.onDestruction: {
        if (moveAnim.running && task.hostTaskList) {
            task.hostTaskList.animationsRunning -= 1;
        }
    }
}

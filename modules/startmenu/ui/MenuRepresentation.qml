/***************************************************************************
 *   License: GPL-3.0-or-later
 *   Author: Jeysef
 *
 *   Windows 11 Start shell: search, scrollable Pinned / Recent / All,
 *   and independent account / folder / power footer.
 *   Pages live in pages/, shared components in components/.
 *   Keyboard input is handled by a single top-level handler on rootItem
 *   so any printable character appends to the search field regardless
 *   of which page or child widget currently holds focus.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import QtCore
import Qt5Compat.GraphicalEffects
import "code/controlMetrics.js" as ControlMetrics

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kitemmodels 1.0 as KItemModels
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.kicker 0.1 as Kicker

import "components"
import "pages"
import "code/tools.js" as Tools
import "code/theme.js" as Theme
import "code/startMenuMetrics.js" as StartMetrics
import "code/popupPosition.js" as PopupPosition
import "code/popupGeometry.js" as PopupGeometry
import "code/panelCapabilities.js" as PanelCapabilities
import "code/colorType.js" as FooterColors

Item {
    id: main

    // The compact representation is the actual Start button in the panel.
    // Keep this item visible: a hidden toggle item is not a reliable anchor.
    property Item anchorButton: parent
    property var launcherApplet: null
    property var launcherRootModel: null
    property var launcherFavorites: null
    readonly property Item startButton: anchorButton
    property int panelCapabilityRevision: 0
    readonly property var panelContainment: Plasmoid.containment
    readonly property var popupCoordinator: {
        const revision = main.panelCapabilityRevision;
        void revision;
        return PanelCapabilities.findPanelCapability(
            main.panelContainment,
            main.panelContainment ? main.panelContainment.applets : [],
            ["prepareShellPopup", "restoreShellPopupFocus"]);
    }
    readonly property var splitBlurProvider: {
        const revision = main.panelCapabilityRevision;
        void revision;
        return PanelCapabilities.findPanelCapability(
            main.panelContainment,
            main.panelContainment ? main.panelContainment.applets : [],
            ["setSplitPopupBlur"]);
    }
    Connections {
        target: main.splitBlurProvider
        ignoreUnknownSignals: true
        function onPopupBlurPreferencesChanged() {
            root.scheduleDialogBlur();
        }
    }
    // A mapped popup must not retain the focus group of a replaced host.
    onPopupCoordinatorChanged: closePopup()
    onSplitBlurProviderChanged: {
        if (root && root.visible) {
            root.applyDialogSlide();
            root.scheduleDialogBlur();
        }
        if (quickLinksDialog && quickLinksDialog.visible)
            quickLinksDialog.applyQuickLinksSlide();
    }
    Connections {
        target: main.panelContainment
        ignoreUnknownSignals: true
        function onInternalActionsChanged() { ++main.panelCapabilityRevision; }
        function onAppletsChanged() { ++main.panelCapabilityRevision; }
    }
    function closePopup() {
        if (root && root.visible)
            root.closeMenu();
        if (quickLinksDialog && quickLinksDialog.visible)
            quickLinksDialog.visible = false;
    }
    readonly property bool popupVisible: root.visible || quickLinksDialog.visible
    readonly property bool quickLinksShown: quickLinksDialog.visible
    readonly property bool menuShown: root.visible && root.taskbarSearchAnchor === null
    readonly property bool searchShown: root.visible && root.searching
    readonly property bool taskbarSearchActive: searchShown && root.taskbarSearchAnchor !== null
    readonly property string taskbarQuery: taskbarSearchActive ? startSearch.searchText : ""
    readonly property int taskbarCursor: startSearch.cursorPosition
    readonly property bool taskbarEditorFocused: taskbarSearchActive && startSearch.editorFocused
    readonly property var panelWindow: startButton ? startButton.Window.window : null
    readonly property rect panelGeometry: panelWindow
        ? Qt.rect(panelWindow.x, panelWindow.y, panelWindow.width, panelWindow.height) : Qt.rect(0, 0, 0, 0)
    readonly property rect effectiveScreenGeometry: PopupGeometry.resolveScreenGeometry(
        panelWindow, panelContainment, Plasmoid.screenGeometry)
    readonly property bool verticalPanel: Plasmoid.location === PlasmaCore.Types.LeftEdge
        || Plasmoid.location === PlasmaCore.Types.RightEdge
    readonly property real panelExtent: Math.max(0, verticalPanel
        ? (panelGeometry.width || startButton?.width || 0)
        : (panelGeometry.height || startButton?.height || 0))
    // Legacy Dialog does not track every panel move while mapped. Dismiss
    // safely during reconfiguration; the next open uses the new anchor.
    onPanelGeometryChanged: closePopup()

    // Native Plasma positions the popup relative to an Item in the panel's
    // window, including its real output and work area on Wayland and X11.
    // Two alternating invisible anchor items allow PlasmaQuick::Dialog::setVisualParent
    // to synchronously trigger syncToMainItemSize() -> popupPosition() even when
    // switching between Start-origin Search and Taskbar-origin Search at equal width.
    property bool useAltPopupAnchor: false
    Item {
        id: popupAnchor
        width: main.startButton ? main.startButton.width : 0
        height: main.startButton ? main.startButton.height : 0
    }
    Item {
        id: popupAnchorAlt
        width: main.startButton ? main.startButton.width : 0
        height: main.startButton ? main.startButton.height : 0
    }

    function toggleMenu(searchMode, searchAnchor, taskbarBox) {
        if (quickLinksDialog.visible) {
            if (!searchMode) {
                quickLinksDialog.dismiss();
                return;
            }
            quickLinksDialog.visible = false;
        }
        if (root.visible) {
            if (!searchMode && root.taskbarSearchAnchor !== null) {
                root.refreshApplicationModels();
                root.reset(false, null, false);
                updatePopupAnchor();
                root.requestActivate();
                return;
            }
            root.dismissFromUser();
            return;
        }
        if (!startButton || !popupAnchor.Window.window || !popupAnchor.visible
            || startButton.width <= 0 || startButton.height <= 0)
            return;

        // Re-query the existing KDE catalog on a user-initiated Start open.
        // This is a fallback for a missed service database update, not polling.
        if (!searchMode)
            root.refreshApplicationModels();
        // Resolve the requested mode and its size before mapping the popup.
        root.reset(!!searchMode, searchAnchor, taskbarBox);
        updatePopupAnchor();
        if (popupCoordinator)
            popupCoordinator.prepareShellPopup("start", root);
        root.applyDialogSlide();
        root.applyDialogBlur();
        root.visible = true;
        root.requestActivate();
        Qt.callLater(() => {
            if (root.visible)
                root.requestActivate();
        });
    }

    function updatePopupAnchor() {
        if (!startButton || !popupAnchor.Window.window) return;
        const horizontal = Plasmoid.location === PlasmaCore.Types.BottomEdge
                        || Plasmoid.location === PlasmaCore.Types.TopEdge;
        const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
            : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
            : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
            : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
        const pos = startButton.mapToGlobal(0, 0);
        const offset = PopupGeometry.normalOffset(edge, panelGeometry,
            {x: pos.x, y: pos.y, width: startButton.width, height: startButton.height});
        let anchorX = offset.x;
        let anchorWidth = startButton.width;
        if (horizontal) {
            const frameMargins = (root.margins.left + root.margins.right) || 16;
            const span = PopupPosition.horizontalAnchorSpan(
                Plasmoid.configuration.displayPosition, main.effectiveScreenGeometry,
                { x: pos.x, width: startButton.width }, panelGeometry,
                rootItem.width + frameMargins,
                root.searching ? root.taskbarSearchAnchor : null,
                Qt.application.layoutDirection === Qt.RightToLeft || rootItem.LayoutMirroring.enabled);
            anchorX = span.x;
            anchorWidth = span.width;
        }
        if (root.visible) {
            main.useAltPopupAnchor = !main.useAltPopupAnchor;
        }
        const targetAnchor = main.useAltPopupAnchor ? popupAnchorAlt : popupAnchor;
        targetAnchor.x = anchorX;
        targetAnchor.y = offset.y;
        targetAnchor.width = anchorWidth;
        targetAnchor.height = startButton.height;
        if (root.visualParent !== targetAnchor) {
            root.visualParent = targetAnchor;
        }
    }

    // Win+X and the Start button context entry share one small native popup.
    // Only installed, unprivileged system tools are offered.
    function toggleQuickLinks(fromPointer = false) {
        if (quickLinksDialog.visible) {
            quickLinksDialog.dismiss();
            return;
        }
        if (fromPointer && (Date.now() - quickLinksDialog.lastAutoCloseTime) < 250) {
            quickLinksDialog.lastAutoCloseTime = 0;
            return;
        }
        if (!startButton || !quickLinksAnchor.Window.window || !quickLinksAnchor.visible
            || startButton.width <= 0 || startButton.height <= 0)
            return;
        const entries = [
            { text: i18n("Software Center"), icon: "applications-all-symbolic", command: "plasma-discover" },
            { text: i18n("Power Management"), icon: "preferences-system-power-management-symbolic", command: "systemsettings kcm_powerdevilprofilesconfig" },
            { text: i18n("System Information"), icon: "computer-symbolic", command: "kinfocenter" },
            { text: i18n("System Monitor"), icon: "speedometer-symbolic", command: "plasma-systemmonitor" },
            { text: i18n("Settings"), icon: "preferences-system-symbolic", command: "systemsettings" },
            { text: i18n("File Manager"), icon: "system-file-manager-symbolic", command: "dolphin" },
            { text: i18n("Terminal"), icon: "utilities-terminal-symbolic", command: "konsole" },
            { text: i18n("Search"), icon: "edit-find-symbolic", command: "", search: true }
        ].filter(entry => entry.search || String(StandardPaths.findExecutable(entry.command.split(" ")[0], [])).length > 0);
        quickLinksList.model = entries;
        if (root.visible)
            root.closeMenu();
        const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
            : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
            : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
            : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
        const pos = startButton.mapToGlobal(0, 0);
        const offset = PopupGeometry.normalOffset(edge, panelGeometry,
            {x: pos.x, y: pos.y, width: startButton.width, height: startButton.height});
        quickLinksAnchor.x = offset.x;
        quickLinksAnchor.y = offset.y;
        quickLinksAnchor.width = startButton.width;
        quickLinksAnchor.height = startButton.height;
        if (!verticalPanel) {
            const frameMargins = (quickLinksDialog.margins.left + quickLinksDialog.margins.right) || 16;
            const extent = quickLinksList.implicitWidth + frameMargins;
            quickLinksAnchor.width = extent;
            if (Qt.application.layoutDirection === Qt.RightToLeft)
                quickLinksAnchor.x += startButton.width - extent;
        }
        if (popupCoordinator)
            popupCoordinator.prepareShellPopup("start", quickLinksDialog);
        quickLinksDialog.applyQuickLinksSlide();
        quickLinksList.currentIndex = fromPointer ? -1 : 0;
        quickLinksDialog.visible = true;
        quickLinksDialog.requestActivate();
        quickLinksList.positionViewAtBeginning();
        Qt.callLater(() => {
            if (!quickLinksDialog.visible) return;
            quickLinksDialog.requestActivate();
            if (fromPointer)
                quickLinksList.forceActiveFocus();
            else
                quickLinksList.focusRow();
        });
    }

    Item {
        id: quickLinksAnchor
    }

    PlasmaCore.Dialog {
        id: quickLinksDialog
        objectName: "wmQuickLinksPopup"
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.Dialog
        visualParent: quickLinksAnchor
        location: Plasmoid.location
        floating: PopupGeometry.popupGap()
        backgroundHints: root.backgroundHints
        visible: false
        hideOnWindowDeactivate: true
        property double lastAutoCloseTime: 0
        onActiveChanged: {
            if (!active && visible) {
                lastAutoCloseTime = Date.now();
                quickLinksDialog.closeCoordinatedPopup();
            }
        }
        function applyQuickLinksSlide() {
            if (!main.splitBlurProvider || typeof main.splitBlurProvider.setPanelPopupSlide !== "function")
                return;
            const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
            const offset = PopupGeometry.panelSlideOffset(
                edge, main.effectiveScreenGeometry, main.panelGeometry, main.panelExtent);
            main.splitBlurProvider.setPanelPopupSlide(quickLinksList, Plasmoid.location, offset);
        }
        onWidthChanged: if (visible) applyQuickLinksSlide()
        onHeightChanged: if (visible) applyQuickLinksSlide()
        onVisibleChanged: if (visible) applyQuickLinksSlide()
        function closeCoordinatedPopup() {
            applyQuickLinksSlide();
            visible = false;
        }
        function dismiss() {
            applyQuickLinksSlide();
            visible = false;
            if (main.popupCoordinator)
                main.popupCoordinator.restoreShellPopupFocus();
        }

        ListView {
            id: quickLinksList
            clip: true
            LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
            LayoutMirroring.childrenInherit: true
            model: []
            readonly property int rowHeight: StartMetrics.menuRowExtent(quickLinksMetrics.height)
            implicitWidth: Math.max(1, Math.min(
                main.effectiveScreenGeometry.width - (main.verticalPanel ? main.panelExtent : 0) - 32,
                Math.max(232, ...model.map(entry => Math.ceil(quickLinksMetrics.advanceWidth(entry.text)) + 68))))
            implicitHeight: Math.max(1, Math.min(count * rowHeight,
                main.effectiveScreenGeometry.height - (main.verticalPanel ? 0 : main.panelExtent) - 32))
            Layout.minimumWidth: implicitWidth
            Layout.maximumWidth: implicitWidth
            Layout.minimumHeight: implicitHeight
            Layout.maximumHeight: implicitHeight
            FontMetrics { id: quickLinksMetrics; font: Kirigami.Theme.defaultFont }
            function focusRow() {
                if (currentIndex >= 0 && currentItem)
                    currentItem.forceActiveFocus();
                else
                    forceActiveFocus();
            }
            function moveRow(direction) {
                if (count <= 0) return;
                if (currentIndex < 0)
                    currentIndex = direction >= 0 ? 0 : count - 1;
                else
                    currentIndex = (currentIndex + direction + count) % count;
                positionViewAtIndex(currentIndex, ListView.Contain);
                focusRow();
            }
            Keys.onEscapePressed: quickLinksDialog.dismiss()
            Keys.onUpPressed: moveRow(-1)
            Keys.onDownPressed: moveRow(1)
            Keys.onBacktabPressed: moveRow(-1)
            Keys.onTabPressed: event => moveRow(event.modifiers & Qt.ShiftModifier ? -1 : 1)
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat && currentItem) currentItem.activated(); }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat && currentItem) currentItem.activated(); }
            Keys.onSpacePressed: event => { if (!event.isAutoRepeat && currentItem) currentItem.activated(); }
            delegate: PowerOption {
                required property var modelData
                required property int index
                width: quickLinksList.width
                iconSource: modelData.icon
                label: modelData.text
                onHovered: {
                    quickLinksList.currentIndex = index;
                    if (!activeFocus)
                        quickLinksList.forceActiveFocus();
                }
                onNavigationRequested: direction => quickLinksList.moveRow(direction)
                onActivated: {
                    const entry = modelData;
                    if (entry.search) {
                        quickLinksDialog.visible = false;
                        main.openSearch(null, false);
                    } else if (commandSource.exec(entry.command)) {
                        // Launch before releasing the popup's Wayland focus.
                        quickLinksDialog.visible = false;
                    }
                }
            }
        }
    }

    // Both Search entrypoints use the same wider search layout.
    function openSearch(searchAnchor, taskbarBox) {
        if (!root.visible) {
            toggleMenu(true, searchAnchor, taskbarBox);
            return;
        }
        modeMenu.close();
        sharedContextMenu.close();
        powerMenu.close();
        if (root.searching) {
            if (taskbarBox && root.taskbarSearchBox) {
                root.requestActivate();
                Qt.callLater(startSearch.focusSearch);
                return;
            }
            if (!taskbarBox && (root.taskbarSearchAnchor !== null || !searchAnchor)) {
                root.dismissFromUser();
                return;
            }
        }
        root.taskbarSearchAnchor = searchAnchor || null;
        root.taskbarSearchBox = !!taskbarBox;
        root.searching = true;
        main.updatePopupAnchor();
        root.applyDialogBlur();
        root.requestActivate();
        Qt.callLater(startSearch.focusSearch);
    }

    Plasmoid.status: root.visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.PassiveStatus

    Connections {
        target: main.launcherRootModel
        function onRefreshed() { root.setModels(); }
        function onModelReset() { Qt.callLater(root.setModels); }
    }

    PlasmaCore.Dialog {
        id: root

        objectName: "popupWindow"
        // AppletPopup establishes the Plasma shell popup role before the
        // window is mapped. Dialog uses visualParent for placement on show
        // and resize, rather than racing the compositor with x/y writes.
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.Dialog
        visualParent: popupAnchor
        location: Plasmoid.location
        floating: PopupGeometry.popupGap()
        visible: false
        hideOnWindowDeactivate: !main.popupCoordinator
        function closeCoordinatedPopup() { closeMenu(); }

        // Match the panel's popup preference by default, like Quick Settings
        // and the clock. Explicit translucency/opacity choices still override it.
        backgroundHints: {
            const mode = Plasmoid.configuration.menuTranslucency;
            const panelOpaque = (Plasmoid.containmentDisplayHints
                & PlasmaCore.Types.ContainmentPrefersOpaqueBackground) !== 0;
            return (mode === Theme.menuTranslucencyOpaque
                    || (mode === Theme.menuTranslucencyFollowTheme && panelOpaque))
                ? PlasmaCore.Dialog.SolidBackground
                : PlasmaCore.Dialog.StandardBackground;
        }
        onBackgroundHintsChanged: scheduleDialogBlur()
        onWidthChanged: scheduleDialogBlur()
        onHeightChanged: scheduleDialogBlur()

        function applyDialogSlide() {
            if (!main.splitBlurProvider || typeof main.splitBlurProvider.setPanelPopupSlide !== "function")
                return;
            const edge = Plasmoid.location === PlasmaCore.Types.BottomEdge ? "bottom"
                : Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "";
            const offset = PopupGeometry.panelSlideOffset(
                edge, main.effectiveScreenGeometry, main.panelGeometry, main.panelExtent);
            main.splitBlurProvider.setPanelPopupSlide(rootItem, Plasmoid.location, offset);
        }

        function applyDialogBlur() {
            if (!main.splitBlurProvider)
                return;
            main.splitBlurProvider.setSplitPopupBlur(
                rootItem, dialogBlurSurface, dialogBlurSurface, 8,
                root.backgroundHints !== PlasmaCore.Dialog.SolidBackground);
        }

        function scheduleDialogBlur() {
            if (visible && main.splitBlurProvider)
                Qt.callLater(applyVisibleDialogBlur);
        }

        function applyVisibleDialogBlur() {
            if (visible)
                applyDialogBlur();
        }

        property bool searching: false
        property var taskbarSearchAnchor: null
        property bool taskbarSearchBox: false
        // A full taskbar Search keeps the query in its panel box, not a
        // duplicate popup header. Keep the real editor in the popup window
        // so Wayland keyboard focus and native search results remain intact.
        // Reveal the native editor temporarily for IME composition.
        readonly property bool taskbarSearchHome: searching && taskbarSearchBox && !startSearch.composing

        // Keyboard target: 0 = pinned, 1 = all apps, 2 = search results, 3 = recommendations.
        // Pinned and All now share the same scrollable home.
        readonly property var pinnedPage: allAppsPage.allAppsList.headerItem?.pinnedSectionItem ?? null
        property int leftColumnState: 0
        property int recommendationReturnState: 0
        property real recommendationReturnY: 0

        function openRecommendations() {
            if (!rootItem.showRecentSection || leftColumnState >= 2) return;
            recommendationReturnState = leftColumnState;
            allAppsPage.activeScroller.cancelFlick();
            recommendationReturnY = allAppsPage.activeScroller.contentY;
            modeMenu.close();
            sharedContextMenu.close();
            powerMenu.close();
            leftColumnState = 3;
            recommendedPage.reset();
        }

        function closeRecommendations() {
            if (leftColumnState !== 3) return;
            leftColumnState = recommendationReturnState;
            allAppsPage.activeScroller.forceLayout();
            const header = allAppsPage.activeScroller.headerItem;
            if (header && header.moreRecommendationsButton && header.moreRecommendationsButton.visible)
                header.moreRecommendationsButton.forceActiveFocus(Qt.OtherFocusReason);
            else
                startSearch.focusSearch();
            allAppsPage.activeScroller.contentY = recommendationReturnY;
        }

        onSearchingChanged: {
            if (searching) {
                modeMenu.close();
                sharedContextMenu.close();
                powerMenu.close();
                allAppsPage.resetCategory();
                allAppsPage.closeLetterIndex(false);
                leftColumnState = 2;
                // Reset scroll position when entering search mode.
                searchPage.resultsView.contentY = 0;
                searchPage.resultsView.currentIndex = 0;
            } else {
                leftColumnState = 0;
            }
        }

        onVisibleChanged: {
            if (!visible) {
                // Preserve searching & surface width throughout KWin's slide-out animation so
                // closing Search (758 DIP) never shrinks the popup to Start width (626 DIP)
                // mid-transition or leaves a stale narrow window before the next Search open.
                modeMenu.close();
                sharedContextMenu.close();
                powerMenu.close();
            } else {
                applyDialogSlide();
                scheduleDialogBlur();
            }
        }

        function reset(searchMode, searchAnchor, taskbarBox) {
            modeMenu.close();
            sharedContextMenu.close();
            powerMenu.close();
            const wantSearch = !!searchMode;
            startSearch.searchText = "";
            if (!wantSearch) {
                leftColumnState = 0;
            }
            recommendationReturnState = 0;
            recommendationReturnY = 0;
            // Nothing highlighted until hovered or picked with the arrow keys,
            // as on Windows (a ListView makes its first item current as soon
            // as it has items, so the first pinned app always looked selected).
            if (root.pinnedPage) {
                root.pinnedPage.favoritesList.currentIndex = -1;
                root.pinnedPage.favoritesList.positionViewAtBeginning();
            }
            allAppsPage.resetCategory();
            allAppsPage.closeLetterIndex(false);
            allAppsPage.allAppsList.currentIndex = -1;
            allAppsPage.allAppsList.positionViewAtBeginning();
            // Reset the search filter pills to "All".
            searchPage.resultsView.singleRunner = "";
            taskbarSearchAnchor = searchAnchor || null;
            taskbarSearchBox = !!taskbarBox;
            if (searching === wantSearch) {
                if (wantSearch) {
                    searchPage.resultsView.contentY = 0;
                    searchPage.resultsView.currentIndex = 0;
                    leftColumnState = 2;
                } else {
                    leftColumnState = 0;
                }
            } else {
                searching = wantSearch;
            }
            // Defer focus until the dialog has finished laying out.
            Qt.callLater(startSearch.focusSearch);
        }

        function closeMenu() {
            modeMenu.close();
            sharedContextMenu.close();
            powerMenu.close();
            applyDialogSlide();
            root.visible = false;
        }

        function dismissFromUser() {
            closeMenu();
            if (main.popupCoordinator)
                main.popupCoordinator.restoreShellPopupFocus();
        }

        FocusScope {
            id: rootItem

            LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
            LayoutMirroring.childrenInherit: true

            readonly property int margin: StartMetrics.contentSideMargin
            readonly property rect screen: main.effectiveScreenGeometry
            readonly property var surfaceSize: PopupPosition.surfaceSize(
                Plasmoid.configuration.startMenuSize, screen, main.panelExtent, main.verticalPanel, margin, root.searching)
            readonly property bool showRecentSection: Plasmoid.configuration.showRecentSection
                && (Plasmoid.configuration.showRecentApps || Plasmoid.configuration.showRecentDocs)
            objectName: "wmStartSearchSurface"
            Item {
                id: dialogBlurSurface
                x: -root.margins.left
                y: -root.margins.top
                width: Math.max(0, rootItem.width + root.margins.left + root.margins.right)
                height: Math.max(0, rootItem.height + root.margins.top + root.margins.bottom)
                enabled: false
                onWidthChanged: root.scheduleDialogBlur()
                onHeightChanged: root.scheduleDialogBlur()
            }
            // Keep a fixed height and a mode-specific width. Explicit layout
            // limits prevent result contents or the hidden footer from resizing
            // the dialog. Width changes only when entering or leaving Search.
            implicitWidth: surfaceSize.width
            implicitHeight: surfaceSize.height
            width: surfaceSize.width
            height: surfaceSize.height
            Layout.minimumWidth: surfaceSize.width
            Layout.maximumWidth: surfaceSize.width
            Layout.minimumHeight: surfaceSize.height
            Layout.maximumHeight: surfaceSize.height
            focus: true
            onWidthChanged: if (root.visible) main.updatePopupAnchor()

            // Note: do NOT auto-redirect to the search field here.
            // onFocusChanged fires when any child calls forceActiveFocus(),
            // and stealing focus back makes it impossible to type from lists.
            // Initial search focus is handled by reset().

            Plasma5Support.DataSource {
                id: commandSource
                engine: "executable"
                connectedSources: []

                onNewData: function (source, data) {
                    disconnectSource(source);
                }

                function exec(cmd) {
                    if (typeof cmd !== "string" || !cmd.length)
                        return false;
                    connectSource(cmd);
                    return true;
                }
            }

            KCoreAddons.KUser { id: kuser }

            KItemModels.KSortFilterProxyModel {
                id: sortedAppsModel

                sortRoleName: {
                    var m = Plasmoid.configuration.allAppsSortMode;
                    if (m === 4) return "description";
                    if (m === 2 || m === 3) return "url";
                    return "display";
                }
                sortOrder: {
                    var m = Plasmoid.configuration.allAppsSortMode;
                    return (m === 1 || m === 3) ? Qt.DescendingOrder : Qt.AscendingOrder;
                }

                // Map a proxy row through to the source model so delegates
                // can call view.model.trigger(index, ...) uniformly whether
                // the model is the favorites model or this sorted proxy.
                function trigger(row, actionId, argument) {
                    var srcIdx = mapToSource(index(row, 0));
                    if (srcIdx.valid && sourceModel) {
                        return sourceModel.trigger(srcIdx.row, actionId, argument);
                    }
                    return false;
                }

                property var favoritesModel: sourceModel ? sourceModel.favoritesModel : null
            }

            // KDE provides real freedesktop membership. WindowsCategories
            // maps it to Windows-style buckets instead of exposing KDE labels.
            Kicker.AppsModel {
                id: nativeCategoryModel
                flat: true
                sorted: true
                showTopLevelItems: true
                showSeparators: false
                appletInterface: main.launcherApplet
            }

            Connections {
                target: nativeCategoryModel
                function onModelAboutToBeReset() {
                    allAppsPage.resetCategory();
                }
            }

            Kicker.RecentUsageModel {
                id: categoryPopularity
                shownItems: Kicker.RecentUsageModel.OnlyApps
                ordering: Kicker.RecentUsageModel.Popular
            }

            Kicker.RecentUsageModel {
                id: recentUsage
                shownItems: Plasmoid.configuration.showRecentApps && Plasmoid.configuration.showRecentDocs
                    ? Kicker.RecentUsageModel.AppsAndDocs
                    : Plasmoid.configuration.showRecentApps
                        ? Kicker.RecentUsageModel.OnlyApps : Kicker.RecentUsageModel.OnlyDocs
                ordering: Kicker.RecentUsageModel.Recent
            }

            StartSearchField {
                id: startSearch
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: rootItem.margin
                anchors.topMargin: root.taskbarSearchHome ? 0 : 16
                // Full taskbar search box already supplies the visible prompt.
                // Keep the same focused editor alive for typing/IME. Only
                // composition, not committed query text, reveals the editor.
                mirrorInPanel: root.taskbarSearchHome
                height: root.taskbarSearchHome ? 0 : implicitHeight
                opacity: root.taskbarSearchHome ? 0 : 1
                clip: true

                searchMode: root.searching
                onSearchRequested: root.searching = true
                onSearchTextChanged: {
                    if (startSearch.searchText.length > 0) root.searching = true;
                    sharedContextMenu?.close();
                    // Explicitly push the query to Milou ResultsView.
                    if (startSearch.searchText.length === 0)
                        searchPage.resultsView.singleRunner = "";
                    searchPage.resultsView.queryString = startSearch.searchText;
                    // Reset scroll to top on new query — only when
                    // the search page is active to avoid warnings
                    // from setting properties on a non-visible view.
                    if (root.leftColumnState === 2) {
                        searchPage.resultsView.contentY = 0;
                        searchPage.resultsView.currentIndex = 0;
                    }
                }
                onSearchFocusResults: rootItem.focusActivePageResults()
                onSearchNavUp: rootItem.navigateFromSearch(-1)
                onSearchNavDown: rootItem.navigateFromSearch(1)
                onSearchActivateFirstResult: {
                    rootItem.activateCurrentItem();
                }
                onSearchEscapePressed: {
                    if (sharedContextMenu.opened) {
                        sharedContextMenu.close();
                    } else if (modeMenu.visible) {
                        modeMenu.close();
                    } else if (powerMenu.opened) {
                        powerMenu.close();
                    } else if (startSearch.searchText !== "") {
                        startSearch.searchText = "";
                        startSearch.focusSearch();
                    } else if (root.searching) {
                        root.dismissFromUser();
                    } else if (root.leftColumnState === 3) {
                        root.closeRecommendations();
                    } else if (allAppsPage.letterIndexOpen) {
                        allAppsPage.closeLetterIndex(true);
                    } else if (allAppsPage.inCategory) {
                        allAppsPage.backToCategories();
                    } else if (root.leftColumnState === 1) {
                        root.leftColumnState = 0;
                        allAppsPage.allAppsList.positionViewAtBeginning();
                        startSearch.focusSearch();
                    } else {
                        root.dismissFromUser();
                    }
                }
                onTabOut: rootItem.focusActivePageResults()
            }

            Item {
                id: pageArea
                anchors.top: startSearch.bottom
                anchors.bottom: footer.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: rootItem.margin
                anchors.topMargin: root.taskbarSearchHome ? 24 : 22
                anchors.bottomMargin: root.searching ? 12 : 0

                AllAppsPage {
                    id: allAppsPage
                    anchors.fill: parent
                    visible: root.leftColumnState < 2
                    scrollbarEdgeOffset: Math.max(0, rootItem.margin - 4)
                    showAllSection: Plasmoid.configuration.showAllSection
                    flatModel: sortedAppsModel
                    categoryModel: nativeCategoryModel
                    categoryUsageModel: categoryPopularity
                    categoryMode: Plasmoid.configuration.allAppsViewMode === 2
                    gridMode: Plasmoid.configuration.allAppsViewMode === 1
                    alphabeticalGrouping: Plasmoid.configuration.allAppsSortMode === 0
                        || Plasmoid.configuration.allAppsSortMode === 1
                    descending: Plasmoid.configuration.allAppsSortMode === 1
                    onApplicationActivated: root.closeMenu()
                    onAppContextMenuRequested: function(entry, x, y) {
                        const actions = Tools.buildAppActions(i18n, main.launcherFavorites,
                            entry.favoriteId || "", entry.url || "", entry.actionList || null);
                        if (!actions.length) return;
                        const pos = allAppsPage.mapToItem(sharedContextMenu, x, y);
                        rootItem.openContextMenu(actions, pos.x, pos.y, {
                            model: sortedAppsModel, index: entry.index
                        });
                    }
                    onKeyNavUpFromList: {
                        root.leftColumnState = 0;
                        allAppsPage.allAppsList.positionViewAtBeginning();
                        startSearch.focusSearch();
                    }

                    homeHeader: Component {
                        ColumnLayout {
                            width: allAppsPage.allAppsList.contentColumnWidth
                            height: implicitHeight
                            spacing: 20
                            property alias pinnedSectionItem: pinnedSection
                            property alias viewSelectorItem: viewSelector
                            property alias moreRecommendationsButton: moreRecommendations

                            PinnedPage {
                                id: pinnedSection
                                Layout.fillWidth: true
                                visible: Plasmoid.configuration.showPinnedSection && favoritesList.count > 0
                                favoritesList.model: main.launcherFavorites
                                onApplicationActivated: root.closeMenu()
                                onAppContextMenuRequested: function(entry, row, x, y) {
                                    const actions = Tools.buildAppActions(i18n, main.launcherFavorites,
                                        entry.favoriteId || "", entry.url || "", entry.actionList || null);
                                    if (!actions.length) return;
                                    const pos = pinnedSection.mapToItem(sharedContextMenu, x, y);
                                    rootItem.openContextMenu(actions, pos.x, pos.y, {
                                        model: main.launcherFavorites, index: row
                                    });
                                }
                                onShowAllAppsRequested: {
                                    root.leftColumnState = 1;
                                    allAppsPage.scrollToAll();
                                    allAppsPage.tryActivate(0);
                                }
                                onKeyNavUpFromList: startSearch.focusSearch()
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                visible: rootItem.showRecentSection && recentGrid.count > 0
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    text: i18n("Recommended")
                                    Accessible.description: i18n("Recently used applications and documents")
                                    font.weight: Font.DemiBold
                                }
                                AToolButton {
                                    id: moreRecommendations
                                    objectName: "wmStartRecommendationsMore"
                                    visible: recentGrid.count > recentGrid.recentColumns * 2
                                    flat: true
                                    linkStyle: true
                                    iconName: "go-next-symbolic"
                                    text: i18n("More")
                                    onClicked: root.openRecommendations()
                                }
                            }

                            GridView {
                                id: recentGrid
                                Layout.fillWidth: true
                                readonly property int recentColumns: width >= 8 * StartMetrics.gridCellWidth ? 3 : 2
                                Layout.preferredHeight: Math.min(2, Math.ceil(count / recentColumns)) * cellHeight
                                layoutDirection: recentGrid.LayoutMirroring.enabled ? Qt.RightToLeft : Qt.LeftToRight
                                cellWidth: Math.max(1, Math.floor(width / recentColumns))
                                cellHeight: 48
                                visible: rootItem.showRecentSection && count > 0
                                model: rootItem.showRecentSection ? recentUsage : null
                                clip: true
                                // The outer list is the only vertical scroller.
                                interactive: false
                                boundsBehavior: Flickable.StopAtBounds
                                currentIndex: -1
                                function activateRow(row) {
                                    if (row >= 0 && row < count && recentUsage.trigger(row, "", null))
                                        root.closeMenu();
                                }
                                delegate: ListItemDelegate {
                                    id: recentEntry
                                    required property int index
                                    required property var model
                                    appData: model
                                    itemIndex: index
                                    iconSize: 28
                                    showDescription: true
                                    contextHandler: (data, row, x, y) => {
                                        const actions = Tools.buildAppActions(i18n, main.launcherFavorites,
                                            data.favoriteId || "", data.url || "", data.actionList || null);
                                        if (!actions.length) return;
                                        const pos = recentEntry.mapToItem(sharedContextMenu, x, y);
                                        rootItem.openContextMenu(actions, pos.x, pos.y, {
                                            model: recentUsage, index: row
                                        });
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                visible: Plasmoid.configuration.showAllSection
                                Layout.bottomMargin: Kirigami.Units.smallSpacing
                                spacing: Kirigami.Units.smallSpacing

                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    text: i18n("All")
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    font.weight: Font.DemiBold
                                }

                                PlasmaComponents3.Button {
                                    id: viewSelector
                                    Layout.preferredHeight: 30
                                    readonly property var modes: [i18n("List"), i18n("Grid"), i18n("Category")]
                                    // Fit all translated labels once, not the current
                                    // label or an arbitrary minimum width. The arrow
                                    // and right edge stay fixed across mode changes.
                                    readonly property real widestLabel: Math.max(...modes.map(mode =>
                                        selectorFont.advanceWidth(i18n("View: %1", mode))))
                                    leftPadding: 8
                                    rightPadding: 8
                                    Layout.minimumWidth: 0
                                    Layout.preferredWidth: Math.ceil(widestLabel) + 4 + leftPadding + rightPadding + 6 + 12
                                    Layout.maximumWidth: Layout.preferredWidth
                                    text: i18n("View: %1", modes[Plasmoid.configuration.allAppsViewMode] || modes[0])
                                    FontMetrics { id: selectorFont; font: viewSelector.font }
                                    contentItem: RowLayout {
                                        spacing: 6
                                        PlasmaComponents3.Label {
                                            Layout.fillWidth: true
                                            text: viewSelector.text
                                            font: viewSelector.font
                                            Layout.minimumWidth: 0
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            horizontalAlignment: viewSelector.LayoutMirroring.enabled ? Text.AlignLeft : Text.AlignRight
                                        }
                                        Item {
                                            Layout.preferredWidth: 12
                                            Layout.preferredHeight: 12
                                            NativeGlyph {
                                                anchors.fill: parent
                                                roleName: "go-down-symbolic"
                                            }
                                        }
                                    }
                                    background: Rectangle {
                                        radius: ControlMetrics.controlCornerRadius
                                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                            Kirigami.Theme.textColor.b, viewSelector.down ? 0.12
                                                : (viewSelector.hovered || viewSelector.visualFocus
                                                    || (modeMenu.visible && modeMenu.anchorItem === viewSelector)) ? 0.06 : 0)
                                    }
                                    onClicked: rootItem.openViewMode(viewSelector)

                                }
                            }
                        }
                    }
                }

                RecommendedPage {
                    id: recommendedPage
                    anchors.fill: parent
                    visible: root.leftColumnState === 3
                    opacity: visible ? 1 : 0
                    Behavior on opacity {
                        enabled: recommendedPage.visible
                        NumberAnimation {
                            duration: Kirigami.Units.shortDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: StartMetrics.openSpline
                        }
                    }
                    sourceModel: rootItem.showRecentSection ? recentUsage : null
                    onBackRequested: root.closeRecommendations()
                    onLaunchRequested: row => {
                        if (recentUsage.trigger(row, "", null)) root.closeMenu();
                    }
                    onContextRequested: function(entry, row, x, y) {
                        const actions = Tools.buildAppActions(i18n, main.launcherFavorites,
                            entry.favoriteId || "", entry.url || "", entry.actionList || null);
                        if (!actions.length) return;
                        const pos = recommendedPage.mapToItem(sharedContextMenu, x, y);
                        rootItem.openContextMenu(actions, pos.x, pos.y, {model: recentUsage, index: row});
                    }
                }

                PlasmaComponents3.Label {
                    objectName: "wmStartEmptyHomeLabel"
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 32)
                    visible: root.leftColumnState < 2
                        && !rootItem.hasPinnedApps()
                        && !(rootItem.showRecentSection && recentUsage.count > 0)
                        && !(Plasmoid.configuration.showAllSection && sortedAppsModel.count > 0)
                    text: i18n("No items to show")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: Kirigami.Theme.disabledTextColor
                    font: Kirigami.Theme.defaultFont
                }

                Loader {
                    id: searchHome
                    anchors.fill: parent
                    active: root.visible && root.searching && startSearch.searchText.length === 0
                    visible: active
                    sourceComponent: SearchHome {
                        suggestedModel: Plasmoid.configuration.showSearchSuggestions
                            && (Plasmoid.configuration.showRecentApps || Plasmoid.configuration.showRecentDocs) ? recentUsage : null
                        topAppsModel: Plasmoid.configuration.showSearchTopApps
                            && Plasmoid.configuration.showRecentApps ? categoryPopularity : null
                        showQuickSearches: Plasmoid.configuration.showSearchQuickSearches
                        onSearchRequested: query => {
                            searchPage.resultsView.singleRunner = "krunner_systemsettings";
                            startSearch.searchText = query;
                            startSearch.focusSearch();
                        }
                        onApplicationActivated: root.closeMenu()
                    }
                }

                SearchPage {
                    id: searchPage
                    anchors.fill: parent
                    visible: root.searching && startSearch.searchText.length > 0
                    scrollbarEdgeOffset: Math.max(0, rootItem.margin - 4)
                    searching: root.searching
                    appLookup: urls => rootItem.lookupAppByUrls(urls)
                    favoritesModel: main.launcherFavorites
                    appsModel: sortedAppsModel
                    onApplicationActivated: root.closeMenu()
                    onFocusSearchRequested: startSearch.focusSearch()
                    onContextMenuRequested: function(actions, x, y, context) {
                        var pos = searchPage.mapToItem(sharedContextMenu, x, y);
                        rootItem.openContextMenu(actions, pos.x, pos.y, context);
                    }
                }
            }

            Rectangle {
                id: footer
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                visible: !root.searching
                height: visible ? 56 : 0
                color: "transparent"

                // Extend into the native frame inset without covering its border.
                Rectangle {
                    objectName: "wmStartFooterSurface"
                    x: 1 - root.margins.left
                    width: Math.max(0, footer.width + root.margins.left + root.margins.right - 2)
                    height: Math.max(0, footer.height + root.margins.bottom - 1)
                    radius: Math.max(0, root.margins.bottom - 1)
                    topLeftRadius: 0
                    topRightRadius: 0
                    color: FooterColors.footerTint(FooterColors.isDark(Kirigami.Theme.backgroundColor))
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: FooterColors.divider(FooterColors.isDark(Kirigami.Theme.backgroundColor))
                    }
                }

                RowLayout {
                    id: footerRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: rootItem.margin
                    anchors.rightMargin: rootItem.margin
                    spacing: 8

                    PlasmaComponents3.ToolButton {
                        id: accountButton
                        text: Plasmoid.configuration.hideAccountIdentity ? "" : (kuser.fullName || kuser.loginName)
                        Layout.maximumWidth: rootItem.width * 0.32
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        Accessible.name: i18n("Account")
                        Accessible.description: accountButton.text || i18n("Account")
                        onClicked: rootItem.toggleFooterMenu(accountButton, true)
                        contentItem: RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            Item {
                                id: avatarArea
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                Layout.alignment: Qt.AlignVCenter
                                Image {
                                    id: userAvatar
                                    anchors.fill: parent
                                    source: {
                                        if (Plasmoid.configuration.hideAccountIdentity)
                                            return "";
                                        const face = String(kuser.faceIconUrl || "");
                                        return face && !face.endsWith("/faces/.face.icon") ? kuser.faceIconUrl : "";
                                    }
                                    sourceSize: Qt.size(Math.max(1, Math.ceil(width * Screen.devicePixelRatio)),
                                                        Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
                                    cache: false
                                    fillMode: Image.PreserveAspectCrop
                                    visible: status === Image.Ready
                                    layer.enabled: visible && GraphicsInfo.api !== GraphicsInfo.Software
                                    layer.effect: OpacityMask {
                                        maskSource: Rectangle {
                                            width: avatarArea.width
                                            height: avatarArea.height
                                            radius: width / 2
                                        }
                                    }
                                }
                                DefaultAccountPortrait {
                                    anchors.fill: parent
                                    compact: true
                                    visible: userAvatar.status !== Image.Ready
                                    showImported: !Plasmoid.configuration.hideAccountIdentity
                                }
                            }
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                visible: !Plasmoid.configuration.hideAccountIdentity
                                text: accountButton.text
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                            }
                        }
                        PlasmaComponents3.ToolTip {
                            text: i18n("Account")
                            visible: accountButton.hovered && !powerMenu.opened && !sharedContextMenu.opened && !modeMenu.opened
                        }
                    }

                    Item { Layout.fillWidth: true }

                    SystemLocationsRow {
                        id: systemLocations
                        visible: Plasmoid.configuration.showRightColumn
                        Layout.fillWidth: false
                        Layout.preferredWidth: visible ? Math.min(implicitWidth, Math.floor(rootItem.width * 0.58)) : 0
                        Layout.maximumWidth: implicitWidth
                        Layout.minimumWidth: 0
                        executable: commandSource
                        suppressToolTips: powerMenu.opened || sharedContextMenu.opened || modeMenu.opened
                        onShortcutInvoked: root.closeMenu()
                    }

                    PlasmaComponents3.ToolButton {
                        id: powerButton
                        visible: Plasmoid.configuration.showShutdownButton
                        text: i18n("Power")
                        icon.width: 16
                        icon.height: 16
                        display: PlasmaComponents3.AbstractButton.IconOnly
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        Layout.alignment: Qt.AlignVCenter
                        contentItem: Item {
                            NativeGlyph {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                roleName: "system-shutdown-symbolic"
                            }
                        }
                        onClicked: rootItem.toggleFooterMenu(powerButton, false)
                        PlasmaComponents3.ToolTip {
                            text: parent.text
                            visible: powerButton.hovered && !powerMenu.opened && !sharedContextMenu.opened && !modeMenu.opened
                        }
                    }
                }
            }

            // Owned by the stable dialog, never by a disposable ListView header.
            ViewModeMenu {
                id: modeMenu
                parent: rootItem
                modes: [i18n("List"), i18n("Grid"), i18n("Category")]
                currentMode: Plasmoid.configuration.allAppsViewMode
                onModeChosen: index => {
                    if (index === Plasmoid.configuration.allAppsViewMode) return;
                    const anchor = allAppsPage.captureViewAnchor();
                    Plasmoid.configuration.allAppsViewMode = index;
                    // Recreate the header in the new scroller before the next
                    // frame. Do not select an app or change the page state.
                    allAppsPage.restoreViewAnchor(anchor, true);
                }
            }

            // ── Account / power popup ────────────────────────────────────
            ShutdownMenu {
                id: powerMenu
                anchors.fill: parent
                onClosed: {
                    if (root.visible && powerMenu.visualParent)
                        powerMenu.visualParent.forceActiveFocus();
                }
                onAccountSettingsRequested: {
                    commandSource.exec("systemsettings kcm_users");
                    root.closeMenu();
                }
                onActionInvoked: root.closeMenu()
            }

            // ── Shared context menu for list delegates ─────────────────────
            ContextMenu {
                id: sharedContextMenu
                anchors.fill: parent
                onActionTriggered: function(actionId, argument, context) {
                    rootItem.handleContextAction(actionId, argument, context)
                }
            }

            // Every entry point participates in the same scene-local menu
            // exclusivity rule, including mouse clicks received during a
            // modal popup's close transition.
            function openContextMenu(actions, x, y, context) {
                modeMenu.close();
                powerMenu.close();
                sharedContextMenu.open(actions, x, y, context);
            }
            function openViewMode(button) {
                sharedContextMenu.close();
                powerMenu.close();
                modeMenu.openAt(button);
            }
            function toggleFooterMenu(button, account) {
                sharedContextMenu.close();
                modeMenu.close();
                powerMenu.toggleAt(button, account);
            }

            function handleContextAction(actionId, argument, context) {
                // Milou runner actions: invoke the named action on the
                // current match via ResultsView.runAction().
                if (actionId === "_milou_runner_action" && context && context.kind === "milou") {
                    if (argument && typeof argument.actionIndex !== "undefined") {
                        searchPage.resultsView.currentIndex = argument.matchIndex
                        searchPage.resultsView.runAction(argument.actionIndex)
                    }
                    return
                }

                // "Open" fallback for results with no runner actions
                // (e.g. plain app launches from krunner_services).
                if (actionId === "_milou_open" && context && context.kind === "milou") {
                    if (argument) {
                        searchPage.resultsView.currentIndex = argument.matchIndex
                        searchPage.resultsView.runCurrentIndex(null)
                    }
                    return
                }

                var model = context ? (context.resolvedModel || context.model) : null;
                var idx = context ? (context.resolvedIndex !== undefined ? context.resolvedIndex : context.index) : -1;
                var close = (Tools.triggerAction(model, idx, actionId, argument) === true);
                if (close) {
                    root.closeMenu();
                }
            }

            function hasPinnedApps() {
                return Plasmoid.configuration.showPinnedSection
                    && root.pinnedPage && root.pinnedPage.favoritesList.count > 0;
            }

            function navigateFromSearch(direction) {
                if (searchHome.active) {
                    if (searchHome.item) searchHome.item.focusFirst();
                    return;
                }
                if (root.leftColumnState === 0 && !hasPinnedApps())
                    root.leftColumnState = 1;
                const page = root.leftColumnState === 0 ? root.pinnedPage
                           : root.leftColumnState === 1 ? allAppsPage
                           : root.leftColumnState === 3 ? recommendedPage : searchPage;
                if (!page)
                    return;
                if (direction < 0)
                    page.navigateUp();
                else
                    page.navigateDown();
                focusActivePageResults();
            }

            function focusActivePageResults() {
                if (searchHome.active) {
                    if (searchHome.item) searchHome.item.focusFirst();
                    return;
                }
                if (root.leftColumnState === 0 && !hasPinnedApps())
                    root.leftColumnState = 1;
                if (root.leftColumnState === 0) {
                    root.pinnedPage.tryActivate(Math.max(0, root.pinnedPage.favoritesList.currentIndex));
                } else if (root.leftColumnState === 1 && allAppsPage.allAppsList.count > 0) {
                    allAppsPage.tryActivate(Math.max(0, allAppsPage.activeView.currentIndex));
                } else if (root.leftColumnState === 3) {
                    recommendedPage.focusResults();
                } else if (root.leftColumnState === 2 && searchPage.resultsView.count > 0) {
                    searchPage.tryActivate(Math.max(0, searchPage.resultsView.currentIndex), 0);
                } else if (!root.searching) {
                    accountButton.forceActiveFocus();
                }
            }

            function activateCurrentItem() {
                if (searchHome.active) return;
                if (root.leftColumnState === 0) {
                    root.pinnedPage?.activateCurrent();
                } else if (root.leftColumnState === 1) {
                    allAppsPage.activateCurrent();
                } else if (root.leftColumnState === 3) {
                    recommendedPage.activateCurrent();
                } else if (root.leftColumnState === 2) {
                    searchPage.activateCurrent();
                }
            }

            // Reuse the existing alphabetical snapshot. A second hidden
            // Repeater used to allocate one visual Item for every app.
            function lookupAppByUrls(urls) {
                return allAppsPage.lookupAppByUrls(urls);
            }

            // ── Single global keyboard handler ─────────────────────────────
            //
            // Registered once on rootItem. Any printable character typed
            // anywhere in the menu appends to the search field and switches
            // to the search page. Escape/Backspace route to search or close.
            // Navigation keys (Tab, arrows, Enter) are left for children to
            // handle, and only reach here if no child consumed them.
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape && event.isAutoRepeat) {
                    event.accepted = true;
                    return;
                }
                if (sharedContextMenu.opened) {
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape) sharedContextMenu.handleEscape(event.isAutoRepeat);
                    return;
                }
                if (modeMenu.visible) {
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape) modeMenu.close();
                    return;
                }
                if (powerMenu.opened) {
                    // The footer popup owns input until dismissed.
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape)
                        powerMenu.close();
                    return;
                }

                // Ctrl+digit launches a pinned favorite (1..9).
                if (event.modifiers === Qt.ControlModifier) {
                    var digit = event.key - Qt.Key_1;
                    if (digit >= 0 && digit <= 8) {
                        var favs = main.launcherFavorites;
                        var count = favs ? favs.count : 0;
                        if (digit < count) {
                            event.accepted = true;
                            if (favs.trigger(digit, "", null))
                                root.closeMenu();
                        }
                        return;
                    }
                }

                // Ignore pure modifier presses (Meta/Win key must never compress
                // the taskbar Start logo; only mouse clicks trigger elastic bounce).
                if (event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L
                        || event.key === Qt.Key_Super_R
                        || event.key === Qt.Key_Shift || event.key === Qt.Key_Control
                        || event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr) {
                    return;
                }

                // Let Tab/Backtab navigate the focus chain normally.
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    return;
                }

                if (event.key === Qt.Key_Escape) {
                    event.accepted = true;
                    if (modeMenu.opened) {
                        modeMenu.close();
                    } else if (powerMenu.opened) {
                        powerMenu.close();
                    } else if (root.searching && startSearch.searchText.length > 0) {
                        startSearch.searchText = "";
                        startSearch.focusSearch();
                    } else if (root.searching) {
                        root.dismissFromUser();
                    } else if (root.leftColumnState === 3) {
                        root.closeRecommendations();
                    } else if (allAppsPage.letterIndexOpen) {
                        allAppsPage.closeLetterIndex(true);
                    } else if (allAppsPage.inCategory) {
                        allAppsPage.backToCategories();
                    } else if (root.leftColumnState === 1) {
                        root.leftColumnState = 0;
                        allAppsPage.allAppsList.positionViewAtBeginning();
                        startSearch.focusSearch();
                    } else {
                        root.dismissFromUser();
                    }
                    return;
                }

                // Backspace from a list: delete last search char.
                if (event.key === Qt.Key_Backspace) {
                    event.accepted = true;
                    startSearch.searchText = startSearch.searchText.slice(0, -1);
                    return;
                }

                // Arrow / Enter / Page / Home / End are navigation: let the
                // focused child handle them.
                if (event.key === Qt.Key_Up || event.key === Qt.Key_Down
                        || event.key === Qt.Key_Left || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Enter || event.key === Qt.Key_Return
                        || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown
                        || event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                    return;
                }

                // Any other printable character: append directly to the
                // searchText property (aliased to the TextField's text).
                // This works regardless of which item has focus — no need
                // to steal focus or guard on activeFocus.  The onTextChanged
                // → onSearchingChanged chain handles the page switch.
                // When the search field itself has focus it handles its own
                // input natively and this handler never fires.
                if (event.text !== "" && event.text !== "\t"
                        && !(event.modifiers & Qt.ControlModifier)) {
                    event.accepted = true;
                    startSearch.searchText = startSearch.searchText + event.text;
                }
            }
        }

        function setModels() {
            const next = findRowModel(main.launcherRootModel, "KICKER_ALL_MODEL");
            if (sortedAppsModel.sourceModel !== next) {
                sortedAppsModel.sourceModel = next;
                allAppsPage.resetCategory();
            }
        }

        function refreshApplicationModels() {
            if (!main.launcherRootModel)
                return;
            main.launcherRootModel.refresh();
            nativeCategoryModel.refresh();
            setModels();
        }

        // Locate a rootModel child row by its description.  The Kicker
        // models expose "description" as a Q_PROPERTY (not a data role),
        // so we read it off the model returned by modelForRow().
        function findRowModel(parentModel, description) {
            if (!parentModel) return null;
            for (var i = 0; i < parentModel.rowCount(); i++) {
                var m = parentModel.modelForRow(i);
                if (m && m.description === description) {
                    return m;
                }
            }
            return null;
        }

        Component.onCompleted: {
            reset();
            if (main.launcherRootModel) {
                main.launcherRootModel.refresh();
                setModels();
            }
        }
    }
}

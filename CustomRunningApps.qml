import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Widgets
import qs.Modules.DBar
import qs.Modules.Plugins


PluginComponent {
    id: root

    onHoveredItemChanged: {
        if (hoveredItem)
            return;
        hideTooltip();
    }

    function hideTooltip() {
        if (tooltipLoader.item)
            tooltipLoader.item.hide();
        tooltipLoader.active = false;
    }

    function edgeAnchor(item, popupHeight) {
        if (root.isVertical) {
            const center = item.mapToItem(null, item.width / 2, item.height / 2);
            const x = axis?.edge === "left" ? (barThickness + barSpacing + Theme.spacingXS) : (parentScreen.width - barThickness - barSpacing - Theme.spacingXS);
            return Qt.point(x, center.y + minTooltipY);
        }
        const top = item.mapToItem(null, item.width / 2, 0);
        const screenHeight = parentScreen ? parentScreen.height : Screen.height;
        const y = axis?.edge === "bottom" ? (screenHeight - barThickness - barSpacing - Theme.spacingXS - popupHeight) : (barThickness + barSpacing + Theme.spacingXS);
        return Qt.point(top.x, y);
    }

    // Ported from Modules/SurfaceWidgets/BarPill.qml (DMS 2.1.2), which PluginComponent doesn't inherit
    function contextMenuAnchor() {
        const registration = BarWidgetService.registrationForItem(root);
        if (registration?.context?.owner?.overflowAnchor) {
            const anchor = registration.context.surface.popupAnchor(root);
            if (anchor) {
                const vertical = axis?.isVertical ?? false;
                return {
                    x: anchor.trigger.x + (vertical ? 0 : anchor.trigger.width / 2),
                    y: anchor.trigger.y + (vertical ? anchor.trigger.width / 2 : 0),
                    isVertical: vertical,
                    edge: axis?.edge ?? "top",
                    screen: anchor.screen
                };
            }
        }
        const screen = parentScreen || Screen;
        const vertical = axis?.isVertical ?? false;
        const edge = axis?.edge ?? "top";
        const gap = Math.max(Theme.spacingXS, barSpacing ?? Theme.spacingXS);
        const edgeInset = barThickness + barSpacing + gap;
        const globalPos = mapToGlobal(width / 2, height / 2);
        const relativeX = globalPos.x - (screen.x || 0);
        const relativeY = globalPos.y - (screen.y || 0);
        if (vertical)
            return {
                x: edge === "left" ? edgeInset : screen.width - edgeInset,
                y: relativeY + minTooltipY,
                isVertical: true,
                edge: edge,
                screen: screen
            };
        return {
            x: relativeX,
            y: edge === "bottom" ? screen.height - edgeInset : edgeInset,
            isVertical: false,
            edge: edge,
            screen: screen
        };
    }

    //Size & Spacing
    property int itemPercentage: parseInt(pluginData.itemPercentage) || 100
    property int spaceBetweenItems: parseInt(pluginData.spaceBetweenItems) || 2

    //Indicator Stuff
    property bool showAdditionalIndicator: pluginData.showAdditionalIndicator ?? false
    property string indicatorLocation: pluginData.indicatorLocation || "top"
    property string indicatorType: pluginData.indicatorType || "bar"
    property int indicatorSize: parseInt(pluginData.indicatorSize) || 4
    property int indicatorBarSpan: parseInt(pluginData.indicatorBarSpan) || 80
    property bool showIconBackground: pluginData.showIconBackground ?? true
    property int iconBackgroundSize: pluginData.iconBackgroundSize || 110

    //Hover Stuff
    property bool blockHoverScale: false
    property bool showIndicatorOnHover: pluginData.showIndicatorOnHover ?? true
    property bool showBackgroundOnHover: pluginData.showBackgroundOnHover ?? true
    property bool resizeOnHover: pluginData.resizeOnHover ?? true
    property int resizePercentage: parseInt(pluginData.resizePercentage) || 125

    property bool expandedMode: false
    property var widgetData: null
    property var hoveredItem: null
    property var topBar: null
    property bool isAutoHideBar: false
    readonly property bool noBackground: {
        if (pluginData.overrideBackground === "true") {
            return false;
        }
        else if (pluginData.overrideBackground === "false") {
            return true;
        }
        else {
            return barConfig?.noBackground ?? false;
        }
    }
    readonly property real horizontalPadding: noBackground ? 2 : Theme.spacingS
    readonly property real verticalPadding: noBackground ? 2 : Theme.spacingS
    property Item windowRoot: (Window.window ? Window.window.contentItem : null)

    // Set which apps to display and where
    readonly property var sortedToplevels: {
        _toplevelsUpdateTrigger;
        let toplevels = CompositorService.sortedToplevels;
        if (!toplevels || toplevels.length === 0)
            return [];
        if (pluginData.whichApps === "all")
            toplevels;
        if (pluginData.whichApps === "workspace")
            toplevels = CompositorService.filterCurrentWorkspace(toplevels, parentScreen?.name) || [];
        if (pluginData.whichApps === "display")
            toplevels = CompositorService.filterCurrentDisplay(toplevels, parentScreen?.name) || [];
        return toplevels;
    }

    readonly property real preferredItemSize: {
        const borderWidth = (barConfig?.widgetOutlineEnabled ?? false) ? (barConfig?.widgetOutlineThickness ?? 1) : 0;
        return Math.floor(((itemPercentage / 100) * barThickness) - borderWidth * 2) - 4; //There is some weird implicit spacing of 4 for no reason I can tell...
    }

    readonly property real outlineThickness: (barConfig?.widgetOutlineEnabled ?? false) ? (barConfig?.widgetOutlineThickness ?? 1) : 0;

    readonly property real effectiveBarThickness: {
        if (barThickness > 0 && barSpacing > 0) {
            return barThickness + barSpacing;
        }
        const innerPadding = barConfig?.innerPadding ?? 4;
        const spacing = barConfig?.spacing ?? 4;
        return Math.max(26 + innerPadding * 0.6, Theme.barHeight - 4 - (8 - innerPadding)) + spacing;
    }

    readonly property var barBounds: {
        if (!parentScreen || !barConfig) {
            return {
                "x": 0,
                "y": 0,
                "width": 0,
                "height": 0,
                "wingSize": 0
            };
        }
        const barPosition = axis?.edge === "left" ? 2 : (axis?.edge === "right" ? 3 : (axis?.edge === "top" ? 0 : 1));
        return SettingsData.getBarBounds(parentScreen, effectiveBarThickness, barPosition, barConfig);
    }

    readonly property real barY: barBounds.y

    readonly property real minTooltipY: {
        if (!parentScreen || !isVertical) {
            return 0;
        }

        if (isAutoHideBar) {
            return 0;
        }

        if (parentScreen.y > 0) {
            return effectiveBarThickness;
        }

        return 0;
    }

    //Used to overcome fluttering when using hover icon resizing on window swaping
    Timer {
        id: releaseTimer
        interval: 125
        repeat: false
        onTriggered: blockHoverScale = false
    }

    property int _desktopEntriesUpdateTrigger: 0
    property int _toplevelsUpdateTrigger: 0
    property int _appIdSubstitutionsTrigger: 0





    Connections {
        target: CompositorService
        function onToplevelsChanged() {
            _toplevelsUpdateTrigger++;
        }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            _desktopEntriesUpdateTrigger++;
        }
    }

    Connections {
        target: SettingsData
        function onAppIdSubstitutionsChanged() {
            _appIdSubstitutionsTrigger++;
        }
    }
    readonly property var groupedWindows: {
        if (!SettingsData.runningAppsGroupByApp) {
            return [];
        }
        try {
            if (!sortedToplevels || sortedToplevels.length === 0) {
                return [];
            }
            const appGroups = new Map();
            sortedToplevels.forEach((toplevel, index) => {
                if (!toplevel)
                    return;
                const appId = toplevel?.appId || "unknown";
                if (!appGroups.has(appId)) {
                    appGroups.set(appId, {
                        "appId": appId,
                        "windows": []
                    });
                }
                appGroups.get(appId).windows.push({
                    "toplevel": toplevel,
                    "windowId": index,
                    "windowTitle": toplevel?.title || "(Unnamed)"
                });
            });
            return Array.from(appGroups.values());
        } catch (e) {
            return [];
        }
    }
    readonly property int windowCount: SettingsData.runningAppsGroupByApp ? (groupedWindows?.length || 0) : (sortedToplevels?.length || 0)
    readonly property int calculatedSize: {
        if (windowCount === 0) {
            return 0;
        }
        if (root.expandedMode) {
            return windowCount * preferredItemSize + (windowCount - 1) * Theme.spacingXS + Theme.spacingXS * windowCount;
        } else {
            return windowCount * preferredItemSize + (windowCount - 1) * Theme.spacingXS + Theme.spacingXS + spaceBetweenItems * windowCount;
        }
    }

    width: windowCount > 0 ? (isVertical ? barThickness : calculatedSize) : 0
    height: windowCount > 0 ? (isVertical ? calculatedSize : barThickness) : 0
    visible: windowCount > 0

    Item {
        id: visualBackground
        width: root.width
        height: root.height
        anchors.centerIn: parent
        clip: false

        Rectangle {
            id: outline
            anchors.centerIn: parent
            width: (isVertical ? preferredItemSize + outlineThickness * 2 + root.verticalPadding : parent.width + outlineThickness * 2)
            height: (isVertical ? parent.height + outlineThickness * 2 : preferredItemSize + outlineThickness * 2 + root.verticalPadding)
            radius: noBackground ? 0 : Theme.cornerRadius
            color: "transparent"
            border.width: {
                if (barConfig?.widgetOutlineEnabled ?? false) {
                    return barConfig?.widgetOutlineThickness ?? 1;
                }
                return 0;
            }
            border.color: {
                if (!(barConfig?.widgetOutlineEnabled ?? false)) {
                    return "transparent";
                }
                const colorOption = barConfig?.widgetOutlineColor || "primary";
                const opacity = barConfig?.widgetOutlineOpacity ?? 1.0;
                switch (colorOption) {
                case "surfaceText":
                    return Theme.withAlpha(Theme.surfaceText, opacity);
                case "secondary":
                    return Theme.withAlpha(Theme.secondary, opacity);
                case "primary":
                    return Theme.withAlpha(Theme.primary, opacity);
                default:
                    return Theme.withAlpha(Theme.primary, opacity);
                }
            }
        }

        Rectangle {
            id: background
            anchors.centerIn: parent
            width: (isVertical ? preferredItemSize - outlineThickness * 2 + root.verticalPadding : parent.width - outlineThickness * 2)
            height: (isVertical ? parent.height - outlineThickness * 2 : preferredItemSize - outlineThickness * 2 + root.verticalPadding)
            radius: noBackground ? 0 : Theme.cornerRadius
            color: {
                if (windowCount === 0) {
                    return "transparent";
                }

                if (noBackground) {
                    return "transparent";
                }

                const baseColor = Theme.widgetBaseBackgroundColor;
                const transparency = (root.barConfig && root.barConfig.widgetTransparency !== undefined) ? root.barConfig.widgetTransparency : 1.0;
                if (Theme.widgetBackgroundHasAlpha) {
                    return Qt.rgba(baseColor.r, baseColor.g, baseColor.b, baseColor.a * transparency);
                }
                return Theme.withAlpha(baseColor, transparency);
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        property real scrollAccumulator: 0
        property real touchpadThreshold: 500

        onWheel: wheel => {
            const deltaY = wheel.angleDelta.y;
            const isMouseWheel = Math.abs(deltaY) >= 120 && (Math.abs(deltaY) % 120) === 0;

            const windows = root.sortedToplevels;
            if (windows.length < 2) {
                return;
            }

            if (isMouseWheel) {
                // Direct mouse wheel action
                let currentIndex = -1;
                for (var i = 0; i < windows.length; i++) {
                    if (windows[i].activated) {
                        currentIndex = i;
                        break;
                    }
                }

                let nextIndex;
                if (deltaY < 0) {
                    if (currentIndex === -1) {
                        nextIndex = 0;
                    } else {
                        nextIndex = Math.min(currentIndex + 1, windows.length - 1);
                    }
                } else {
                    if (currentIndex === -1) {
                        nextIndex = windows.length - 1;
                    } else {
                        nextIndex = Math.max(currentIndex - 1, 0);
                    }
                }

                const nextWindow = windows[nextIndex];
                if (nextWindow) {
                    CompositorService.activateToplevel(nextWindow);
                }
            } else {
                // Touchpad - accumulate small deltas
                scrollAccumulator += deltaY;

                if (Math.abs(scrollAccumulator) >= touchpadThreshold) {
                    let currentIndex = -1;
                    for (var i = 0; i < windows.length; i++) {
                        if (windows[i].activated) {
                            currentIndex = i;
                            break;
                        }
                    }

                    let nextIndex;
                    if (scrollAccumulator < 0) {
                        if (currentIndex === -1) {
                            nextIndex = 0;
                        } else {
                            nextIndex = Math.min(currentIndex + 1, windows.length - 1);
                        }
                    } else {
                        if (currentIndex === -1) {
                            nextIndex = windows.length - 1;
                        } else {
                            nextIndex = Math.max(currentIndex - 1, 0);
                        }
                    }

                    const nextWindow = windows[nextIndex];
                    if (nextWindow) {
                        CompositorService.activateToplevel(nextWindow);
                    }

                    scrollAccumulator = 0;
                }
            }

            wheel.accepted = true;
        }
    }

    Loader {
        id: layoutLoader
        anchors.centerIn: parent
        sourceComponent: flowLayout
    }

    Component {
        id: flowLayout
        Flow {
            spacing: spaceBetweenItems + Theme.spacingXS
            flow: root.isVertical ? Flow.TopToBottom : Flow.LeftToRight

            Repeater {
                id: windowRepeater
                model: ScriptModel {
                    values: SettingsData.runningAppsGroupByApp ? groupedWindows : sortedToplevels
                    objectProp: SettingsData.runningAppsGroupByApp ? "appId" : "address"
                }

                delegate: Item {
                    id: delegateItem
                    property bool hovering: false
                    property bool isGrouped: SettingsData.runningAppsGroupByApp
                    property var groupData: isGrouped ? modelData : null
                    property var toplevelData: isGrouped ? (modelData.windows.length > 0 ? modelData.windows[0].toplevel : null) : modelData
                    property bool isFocused: toplevelData ? toplevelData.activated : false
                    property string appId: isGrouped ? modelData.appId : (modelData.appId || "")
                    property string windowTitle: toplevelData ? (toplevelData.title || "(Unnamed)") : "(Unnamed)"
                    property var toplevelObject: toplevelData
                    property int windowCount: isGrouped ? modelData.windows.length : 1

                    property string tooltipText: {
                        root._desktopEntriesUpdateTrigger;
                        const desktopEntry = appId ? DesktopEntries.heuristicLookup(Paths.moddedAppId(appId)) : null;
                        const appName = appId ? Paths.getAppName(appId, desktopEntry) : "Unknown";

                        if (isGrouped && windowCount > 1) {
                            return appName + " (" + windowCount + " windows)";
                        }
                        return appName + (windowTitle ? " • " + windowTitle : "");
                    }
                    readonly property real visualWidth: (widgetData?.runningAppsCompactMode !== undefined ? widgetData.runningAppsCompactMode : SettingsData.runningAppsCompactMode) ? root.preferredItemSize : (root.preferredItemSize + Theme.spacingXS + 120)

                    width: root.preferredItemSize
                    height: root.preferredItemSize

                    // Icon Background
                    Rectangle {
                        id: visualContent
                        width: Math.floor(parent.width * root.iconBackgroundSize / 100)
                        height: Math.floor(parent.height * root.iconBackgroundSize / 100)
                        anchors.centerIn: parent
                        radius: Theme.cornerRadius
                        color: {
                            if (isFocused && root.showIconBackground) {
                                return mouseArea.containsMouse ? Theme.primarySelected : Theme.withAlpha(Theme.primary, 0.2);
                            }
                            return showBackgroundOnHover && mouseArea.containsMouse ? Theme.widgetBaseHoverColor : "transparent";
                        }
                    }

                    // App icon
                    IconImage {
                        id: iconImg
                        anchors.centerIn: parent
                        width: root.preferredItemSize
                        height: root.preferredItemSize
                        source: {
                            root._desktopEntriesUpdateTrigger;
                            root._appIdSubstitutionsTrigger;
                            if (!appId)
                                return "";
                            const moddedId = Paths.moddedAppId(appId);
                            const desktopEntry = DesktopEntries.heuristicLookup(moddedId);
                            return Paths.getAppIcon(appId, desktopEntry);
                        }
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        visible: status === Image.Ready
                        layer.enabled: appId === "org.quickshell"
                        layer.smooth: true
                        layer.mipmap: true
                        layer.effect: MultiEffect {
                            saturation: 0
                            colorization: 1
                            colorizationColor: Theme.primary
                        }
                        transformOrigin: Item.Center
                        scale: resizeOnHover && mouseArea.containsMouse && !blockHoverScale ? resizePercentage / 100 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                        }

                    }

                    // DankIcon {
                    //     anchors.left: parent.left
                    //     anchors.leftMargin: (widgetData?.runningAppsCompactMode !== undefined ? widgetData.runningAppsCompactMode : SettingsData.runningAppsCompactMode) ? Math.round((parent.width - Theme.barIconSize(root.barThickness)) / 2) : Theme.spacingXS
                    //     anchors.verticalCenter: parent.verticalCenter
                    //     size: Theme.barIconSize(root.barThickness)
                    //     name: "sports_esports"
                    //     color: Theme.widgetTextColor
                    //     visible: !iconImg.visible && Paths.isSteamApp(appId)
                    // }

                    // Text {
                    //     anchors.centerIn: parent
                    //     visible: !iconImg.visible && !Paths.isSteamApp(appId)
                    //     text: {
                    //         root._desktopEntriesUpdateTrigger;
                    //         if (!appId)
                    //             return "?";

                    //         const moddedId = Paths.moddedAppId(appId);
                    //         const desktopEntry = DesktopEntries.heuristicLookup(moddedId);
                    //         const appName = Paths.getAppName(appId, desktopEntry);
                    //         return appName.charAt(0).toUpperCase();
                    //     }
                    //     font.pixelSize: 4
                    //     color: Theme.widgetTextColor
                    // }

                    //Indicator
                    Rectangle {

                        property real xPos: .5
                        property real yPos: (root.indicatorLocation === "top") ? 0 : 1

                        x: (parent.width  - width)  * xPos
                        y: (parent.height - height) * yPos

                        height: root.indicatorSize
                        width: {
                            if (root.indicatorType === "circle") {
                                return root.indicatorSize;
                            }
                            else if (root.indicatorType === "bar") {
                                return parent.width * (root.indicatorBarSpan / 100);
                            }
                            return 0;
                        }
                        radius: {
                            if (root.indicatorType === "circle") {
                                return width / 2;
                            }
                            return 2;
                        }
                        color: {
                            if (isFocused && root.showAdditionalIndicator) {
                                return Theme.primary;
                            }
                            return root.showIndicatorOnHover && mouseArea.containsMouse ? Theme.primary : "transparent";
                        }
                    }

                    // Non-Compact Mode, No use currently
                    // Rectangle {
                    //     anchors.right: parent.right
                    //     anchors.bottom: parent.bottom
                    //     anchors.rightMargin: (widgetData?.runningAppsCompactMode !== undefined ? widgetData.runningAppsCompactMode : SettingsData.runningAppsCompactMode) ? -2 : 2
                    //     anchors.bottomMargin: -2
                    //     width: 28
                    //     height: 28
                    //     radius: 7
                    //     color: Theme.primary
                    //     visible: isGrouped && windowCount > 1
                    //     z: 10

                    //     StyledText {
                    //         anchors.centerIn: parent
                    //         text: windowCount > 9 ? "9+" : windowCount
                    //         font.pixelSize: 9
                    //         color: Theme.surface
                    //     }
                    // }

                    StyledText {
                        anchors.left: iconImg.right
                        anchors.leftMargin: Theme.spacingXS
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !(widgetData?.runningAppsCompactMode !== undefined ? widgetData.runningAppsCompactMode : SettingsData.runningAppsCompactMode)
                        text: windowTitle
                        font.pixelSize: Theme.barTextSize(barThickness, barConfig?.fontScale)
                        color: Theme.widgetTextColor
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    MouseArea {
                        id: mouseArea
                        anchors.fill: parent
                        onPressed: root.blockHoverScale = true;
                        onReleased: {
                            root.blockHoverScale = true;
                            releaseTimer.restart();
                        }
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                if (isGrouped && windowCount > 1) {
                                    let currentIndex = -1;
                                    for (var i = 0; i < groupData.windows.length; i++) {
                                        if (groupData.windows[i].toplevel.activated) {
                                            currentIndex = i;
                                            break;
                                        }
                                    }
                                    const nextIndex = (currentIndex + 1) % groupData.windows.length;
                                    CompositorService.activateToplevel(groupData.windows[nextIndex].toplevel);
                                } else if (toplevelObject) {
                                    // Built-in widget uses CompositorService.toggleToplevel(toplevelObject),
                                    // which also minimizes an already-focused window.
                                    CompositorService.activateToplevel(toplevelObject);
                                }
                            } else if (mouse.button === Qt.RightButton) {
                                root.openContextMenu(toplevelObject, delegateItem);
                            } else if (mouse.button === Qt.MiddleButton) {
                                if (typeof toplevelObject?.close === "function")
                                    toplevelObject.close();
                            }
                        }
                        onEntered: {
                            if (!pressed)
                                delegateItem.hovering = true;
                            root.hoveredItem = delegateItem;
                            tooltipLoader.active = true;

                            if (!tooltipLoader.item)
                                return;
                            const anchor = root.edgeAnchor(delegateItem, 35);
                            const alignLeft = root.isVertical && root.axis?.edge === "left";
                            const alignRight = root.isVertical && root.axis?.edge !== "left";
                            tooltipLoader.item.show(delegateItem.tooltipText, anchor.x, anchor.y, root.parentScreen, alignLeft, alignRight);
                        }
                        onExited: {
                            if (!pressed)
                                delegateItem.hovering = false;
                            if (root.hoveredItem === delegateItem)
                                root.hoveredItem = null;
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: tooltipLoader

        active: false

        sourceComponent: DTooltip {}
    }

    function menuAnchorFor(item) {
        const anchor = root.contextMenuAnchor();
        const center = item.mapToGlobal(item.width / 2, item.height / 2);
        if (anchor.isVertical)
            anchor.y = center.y - (anchor.screen.y || 0) + root.minTooltipY;
        else
            anchor.x = center.x - (anchor.screen.x || 0);
        return anchor;
    }

    function openContextMenu(toplevelObject, item) {
        root.hideTooltip();
        windowContextMenu.currentWindow = toplevelObject ?? null;
        windowContextMenu.openFromBar(item ? root.menuAnchorFor(item) : root.contextMenuAnchor());
    }

    DContextMenu {
        id: windowContextMenu

        property var currentWindow: null

        layerNamespace: "dms:running-apps-context-menu"
        menuItems: {
            const items = [];
            if (CompositorService.canMinimize(currentWindow))
                items.push({
                    type: "item",
                    icon: currentWindow?.minimized ? "open_in_full" : "minimize",
                    text: currentWindow?.minimized ? I18n.tr("Restore") : I18n.tr("Minimize"),
                    action: () => {
                        const targetWindow = windowContextMenu.currentWindow;
                        if (!targetWindow)
                            return;
                        if (targetWindow.minimized)
                            CompositorService.activateToplevel(targetWindow);
                        else
                            targetWindow.minimized = true;
                    }
                });
            const scratchpad = CompositorService.windowScratchpadName(currentWindow);
            if (scratchpad)
                items.push({
                    type: "item",
                    icon: "outbox",
                    text: I18n.tr("Move out of scratchpad", "window context menu action, brings the window back from the special workspace"),
                    action: () => CompositorService.moveWindowOutOfSpecial(windowContextMenu.currentWindow)
                });
            for (const name of scratchpad ? [] : CompositorService.specialWorkspaceNames) {
                items.push({
                    type: "item",
                    icon: "inbox",
                    text: name === "special" ? I18n.tr("Move to scratchpad", "window context menu action, sends the window to the unnamed special workspace") : I18n.tr("Move to scratchpad: %1", "%1 is the named special workspace").arg(name),
                    action: () => CompositorService.moveWindowToSpecial(windowContextMenu.currentWindow, name)
                });
            }
            items.push({
                type: "item",
                icon: "close",
                text: I18n.tr("Close"),
                isDestructive: true,
                action: () => windowContextMenu.currentWindow?.close()
            });
            return items;
        }
        onOpenStateChanged: {
            const screenName = root.parentScreen?.name;
            if (!screenName)
                return;
            if (openState)
                TrayMenuManager.registerMenu(screenName, windowContextMenu.contextWindow);
            else
                TrayMenuManager.unregisterMenu(screenName);
        }
        Component.onDestruction: {
            if (openState && root.parentScreen?.name)
                TrayMenuManager.unregisterMenu(root.parentScreen.name);
        }
    }
}
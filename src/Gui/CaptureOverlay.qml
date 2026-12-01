/* SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-FileCopyrightText: 2022 Marco Martin <mart@kde.org>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Window
import Kos.Ui as Kos
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private
import org.kde.kquickimageeditor

/**
 * This page is shown when using the rectangular region capture mode.
 *
 * - There is a `contextWindow` context property that can be used to
 * access the instance of the CaptureWindow.
 * - There is a `SelectionEditor` singleton instance that can be used to
 * access the instance of SelectionEditor instantiated by contextWindow.
 * - There is a `Selection` singleton instance that can be used to
 * access the size and position of the selected area set by SelectionEditor.
 */
MouseArea {
    // This needs to be a mousearea in orcer for the proper mouse events to be correctly filtered
    id: root
    readonly property rect viewportRect: Geometry.mapFromPlatformRect(screenToFollow.geometry, screenToFollow.devicePixelRatio)
    readonly property AnnotationDocument document: annotationsLoader.item?.document ?? null
    readonly property size rawSelectionSize: {
        const logicalSize = SelectionEditor.selection.empty
            ? Qt.size(SelectionEditor.screensRect.width, SelectionEditor.screensRect.height)
            : SelectionEditor.selection.size
        const scale = () => {
            if (Geometry.rectContains(root.viewportRect, SelectionEditor.selection.rect)) {
                return contextWindow.devicePixelRatio
            } else if (!SpectacleCore.videoMode) {
                return SpectacleCore.annotationDocument.imageDpr
            }
            // The scale for KWin's region screencasting raw size is the largest of the overlapped screen scales.
            // If you have 3 screens (125%, 100%, 175% scales) and the region overlaps the 125% and 100% screens,
            // the recording will use the logical selection size times 1.25 for its raw size.
            let dpr = 0
            for (let window of contextWindow.captureWindows) {
                if (Geometry.rectIntersects(SelectionEditor.selection.rect, window.logicalX, window.logicalY, window.width, window.height)) {
                    dpr = Math.max(dpr, window.devicePixelRatio)
                }
            }
            return dpr
        }
        return Geometry.rawSize(logicalSize, scale())
    }

    focus: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    hoverEnabled: true
    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true
    anchors.fill: parent
    enabled: !SpectacleCore.videoPlatform.isRecording

    AnimatedLoader {
        id: annotationsLoader
        anchors.fill: parent
        state: !SpectacleCore.videoMode ? "active" : "inactive"
        animationDuration: Settings.reduceUiMotion ? 0 : Kirigami.Units.veryLongDuration
        sourceComponent: AnnotationEditor {
            enabled: contextWindow.annotating
            editorDocument: SpectacleCore.annotationDocument
            viewportRect: root.viewportRect
        }
    }

    // Sample only the already-captured image/annotation canvas, never the overlay
    // root, toolbars, cursor or other windows. Video capture uses opaque fallback.
    Kos.LiquidBackdrop {
        id: imageBackdrop
        sourceItem: annotationsLoader.item
        active: !SpectacleCore.videoMode && annotationsLoader.item !== null
            && Settings.useLiquidMaterial
        registerAsDefault: true
        blur: 0.35
        maximumTextureSize: 2048
    }

    component ToolButton: QQC.ToolButton {
        id: toolButton
        property bool primaryAction: false
        property string symbol: ""
        readonly property real iconSize: 21
        readonly property bool iconOnly: display === QQC.AbstractButton.IconOnly
        readonly property color textColor: !enabled ? Qt.rgba(1, 1, 1, 0.36) : "#FFFFFF"
        implicitHeight: 34
        focusPolicy: Qt.NoFocus
        display: QQC.AbstractButton.TextBesideIcon
        implicitWidth: iconOnly ? implicitHeight
            : Math.max(2 * implicitHeight,
                       implicitContentWidth + leftPadding + rightPadding)
        width: iconOnly ? height : implicitWidth
        topPadding: (height - Math.max(iconSize, implicitContentHeight)) / 2
        bottomPadding: topPadding
        leftPadding: iconOnly ? (height - iconSize) / 2 : 13
        rightPadding: leftPadding
        icon.width: iconSize
        icon.height: iconSize
        icon.color: textColor
        palette.buttonText: textColor
        font.pixelSize: 15
        font.weight: primaryAction ? Font.DemiBold : Font.Medium
        background: Rectangle {
            radius: height / 2
            color: toolButton.primaryAction
                ? (toolButton.down ? Qt.darker(Kos.AppTheme.accent, 1.12)
                    : toolButton.hovered ? Qt.lighter(Kos.AppTheme.accent, 1.06)
                    : Kos.AppTheme.accent)
                : (toolButton.down || toolButton.checked ? Qt.rgba(1, 1, 1, 0.24)
                    : toolButton.hovered ? Qt.rgba(1, 1, 1, 0.15)
                    : "transparent")
            border.width: !toolButton.primaryAction
                && (toolButton.hovered || toolButton.checked || toolButton.down)
                ? 1 / Screen.devicePixelRatio : 0
            border.color: Qt.rgba(1, 1, 1, 0.18)
            Behavior on color {
                ColorAnimation { duration: Settings.reduceUiMotion ? 0 : 120 }
            }
        }
        contentItem: SymbolLabel {
            control: toolButton
            symbol: toolButton.symbol
                || (toolButton.action && toolButton.action.symbol !== undefined ? toolButton.action.symbol : "")
                || toolButton.icon.name
            color: toolButton.textColor
            iconSize: toolButton.iconSize
        }
        Kos.KosToolTip {
            target: toolButton
            text: toolButton.text
            when: toolButton.iconOnly
            hovered: toolButton.hovered
            showOnFocus: false
            darkAppearance: true
            reduceTransparency: !Settings.useLiquidMaterial
            delay: 350
            font.pixelSize: 12
            cornerRadius: 10
        }
    }
    component CaptureMenuItem: GlassMenuItem {}
    component CaptureMenu: GlassMenu { visionHud: true }

    component ToolBarSizeLabel: SizeLabel {
        height: QmlUtils.toolbarButtonHeight
        size: root.rawSelectionSize
        leftPadding: Kirigami.Units.mediumSpacing
        rightPadding: leftPadding
    }

    Shape {
        id: selectionOverlay
        readonly property real idleDimOpacity: 0.42
        readonly property real selectedDimOpacity: 0.58
        anchors.fill: parent
        // Clip the full selection path at screen edges, without rounding each screen's intersection.
        clip: true
        preferredRendererType: Shape.CurveRenderer
        opacity: if (SpectacleCore.videoPlatform.isRecording
            || (annotationsLoader.visible
                && SelectionEditor.selection.empty
                && root.document && (!root.document.tool.isNoTool
                                     || root.document.undoStackDepth > 0))) {
            return 0
        } else if (SelectionEditor.selection.empty) {
            return idleDimOpacity
        } else {
            return selectedDimOpacity
        }
        LayoutMirroring.enabled: false
        Behavior on opacity {
            NumberAnimation {
                duration: Settings.reduceUiMotion ? 0 : 150
                easing.type: Easing.OutCubic
            }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Settings.useLightMaskColor ? "white" : "black"
            fillRule: ShapePath.OddEvenFill
            PathSvg {
                path: {
                    const outline = selectionRectangle
                    const outer = outline.rectanglePath(0, 0, selectionOverlay.width, selectionOverlay.height)
                    if (!outline.visible) {
                        return outer
                    }
                    // Match the outline's inset and radius clamp, including very small selections.
                    const inset = outline.strokeWidth / 2
                    return outer + outline.roundedRectanglePath(outline.x + inset, outline.y + inset,
                                                               outline.width - outline.strokeWidth,
                                                               outline.height - outline.strokeWidth,
                                                               outline.cornerRadius)
                }
            }
        }
    }

    AnimatedLoader {
        anchors.centerIn: parent
        visible: opacity > 0 && !SpectacleCore.videoPlatform.isRecording
        state: selectionOverlay.opacity === selectionOverlay.idleDimOpacity ? "active" : "inactive"
        animationDuration: Settings.reduceUiMotion ? 0 : 150
        scale: state === "active" ? 1.0 : 0.96
        Behavior on scale {
            NumberAnimation {
                duration: Settings.reduceUiMotion ? 0 : 150
                easing.type: Easing.OutCubic
            }
        }
        sourceComponent: Item {
            id: cropToolHelp
            implicitWidth: helpRow.implicitWidth + 36
            implicitHeight: Math.max(36, helpRow.implicitHeight + 16)

            Kos.VisionGlass {
                anchors.fill: parent
                sourceItem: !SpectacleCore.videoMode ? annotationsLoader.item : null
                radius: height / 2
                reduceTransparency: !Settings.useLiquidMaterial
            }

            RowLayout {
                id: helpRow
                anchors.centerIn: parent
                spacing: 8
                SymbolLabel {
                    symbol: "transform-crop"
                    iconSize: 16
                    color: "#F5F7FA"
                }
                QQC.Label {
                    text: i18nc("@info basic crop tool explanation", "Click and drag to make a selection.")
                    textFormat: Text.PlainText
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    color: "#F5F7FA"
                }
            }
        }
    }


    DashedOutline {
        id: selectionRectangle
        // We need to be a bit careful about staying out of the recorded area
        function roundPos(value: real) : real {
            return SpectacleCore.videoPlatform.isRecording ? dprFloor(value - (strokeWidth + 1 / contextWindow.devicePixelRatio)) : dprRound(value - strokeWidth)
        }
        function roundSize(value: real) : real {
            return SpectacleCore.videoPlatform.isRecording ? dprCeil(value + (strokeWidth + 1 / contextWindow.devicePixelRatio)) : dprRound(value + strokeWidth)
        }
        readonly property color frameColor: Settings.useLightMaskColor ? "black" : "white"
        // Rounded arcs can enter the rectangular recording despite the outward stroke offset.
        cornerRadius: SpectacleCore.videoPlatform.isRecording ? 0 : dprRound(12)
        dashSvgPath: svgPath
        visible: !SelectionEditor.selection.empty
            && Geometry.rectIntersects(Qt.rect(x,y,width,height), Qt.rect(0,0,parent.width, parent.height))
        enabled: root.document?.tool.isNoTool || SpectacleCore.videoMode
        strokeWidth: dprRound(1)
        strokeColor: SpectacleCore.videoPlatform.isRecording ? frameColor : Qt.rgba(0, 0, 0, 0.35)
        dashColor: SpectacleCore.videoPlatform.isRecording ? palette.active.base : Qt.rgba(1, 1, 1, 0.95)
        dashPattern: SpectacleCore.videoPlatform.isRecording ? [0.01, Kirigami.Units.smallSpacing / strokeWidth + 2] : regularDashPattern(5)
        dashCapStyle: SpectacleCore.videoPlatform.isRecording ? ShapePath.RoundCap : ShapePath.FlatCap
        // We need to be a bit careful about staying out of the recorded area
        x: roundPos(SelectionEditor.selection.x - root.viewportRect.x)
        y: roundPos(SelectionEditor.selection.y - root.viewportRect.y)
        width: roundSize(SelectionEditor.selection.right - root.viewportRect.x) - x
        height: roundSize(SelectionEditor.selection.bottom - root.viewportRect.y) - y
    }

    Item {
        x: -root.viewportRect.x
        y: -root.viewportRect.y
        enabled: selectionRectangle.enabled
        component SelectionHandle: Handle {
            visible: enabled && selectionRectangle.visible
                && SelectionEditor.dragLocation === SelectionEditor.None
                && Geometry.rectIntersects(Qt.rect(x,y,width,height), root.viewportRect)
            fillColor: "#FFFFFF"
            strokeColor: Qt.rgba(0, 0, 0, 0.35)
            strokeWidth: dprRound(1)
        }

        SelectionHandle {
            edges: Qt.TopEdge | Qt.LeftEdge
            x: SelectionEditor.handlesRect.x
            y: SelectionEditor.handlesRect.y
        }
        SelectionHandle {
            edges: Qt.LeftEdge
            x: SelectionEditor.handlesRect.x
            y: SelectionEditor.handlesRect.y + SelectionEditor.handlesRect.height/2 - height/2
        }
        SelectionHandle {
            edges: Qt.LeftEdge | Qt.BottomEdge
            x: SelectionEditor.handlesRect.x
            y: SelectionEditor.handlesRect.y + SelectionEditor.handlesRect.height - height
        }
        SelectionHandle {
            edges: Qt.TopEdge
            x: SelectionEditor.handlesRect.x + SelectionEditor.handlesRect.width/2 - width/2
            y: SelectionEditor.handlesRect.y
        }
        SelectionHandle {
            edges: Qt.BottomEdge
            x: SelectionEditor.handlesRect.x + SelectionEditor.handlesRect.width/2 - width/2
            y: SelectionEditor.handlesRect.y + SelectionEditor.handlesRect.height - height
        }
        SelectionHandle {
            edges: Qt.RightEdge
            x: SelectionEditor.handlesRect.x + SelectionEditor.handlesRect.width - width
            y: SelectionEditor.handlesRect.y + SelectionEditor.handlesRect.height/2 - height/2
        }
        SelectionHandle {
            edges: Qt.TopEdge | Qt.RightEdge
            x: SelectionEditor.handlesRect.x + SelectionEditor.handlesRect.width - width
            y: SelectionEditor.handlesRect.y
        }
        SelectionHandle {
            edges: Qt.RightEdge | Qt.BottomEdge
            x: SelectionEditor.handlesRect.x + SelectionEditor.handlesRect.width - width
            y: SelectionEditor.handlesRect.y + SelectionEditor.handlesRect.height - height
        }
    }

    Item { // separate item because it needs to be above the stuff defined above
        id: screensRectItem
        readonly property bool allowToolbars: {
            let emptyHovered = (root.containsMouse || annotationsLoader.item?.hovered) && SelectionEditor.selection.empty
            let menuVisible = ExportMenu.visible
            menuVisible |= OptionsMenu.visible || optionsMenuButton.menu.visible
            menuVisible |= HelpMenu.visible
            menuVisible |= screenshotModeButton.menu.visible
            menuVisible |= RecordingModeMenu.visible || recordingModeButton.menu.visible
            menuVisible |= atbLoader.item?.extraMenuVisible ?? false
            menuVisible |= atbLoader.item?.optionsPopoverVisible ?? false
            let pressed = SelectionEditor.dragLocation || annotationsLoader.item?.anyPressed
            return !SpectacleCore.videoPlatform.isRecording && !pressed
                && (emptyHovered || !SelectionEditor.selection.empty || menuVisible)
        }
        width: SelectionEditor.screensRect.width
        height: SelectionEditor.screensRect.height
        x: -root.viewportRect.x
        y: -root.viewportRect.y

        function getScreenForEdge(yEdge) {
            const centerX = SelectionEditor.selection.empty 
                ? root.viewportRect.x + root.width / 2 
                : SelectionEditor.selection.horizontalCenter;

            
            for (let i = 0; i < Qt.application.screens.length; ++i) {
                const screen = Qt.application.screens[i];
                if (centerX >= screen.virtualX && centerX < screen.virtualX + screen.width &&
                    yEdge >= screen.virtualY && yEdge < screen.virtualY + screen.height) {
                    return Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height);
                }
            }
            
            return getDominantScreenRect();
        }
        function getDominantScreenRect() {
            // No Selection -> Fallback to Center
            if (SelectionEditor.selection.empty) {
                const centerX = root.viewportRect.x + root.width / 2;
                const centerY = root.viewportRect.y + root.height / 2;
                for (let i = 0; i < Qt.application.screens.length; ++i) {
                    const screen = Qt.application.screens[i];
                    if (centerX >= screen.virtualX && centerX < screen.virtualX + screen.width &&
                        centerY >= screen.virtualY && centerY < screen.virtualY + screen.height) {
                        return Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height);
                    }
                }
                return root.viewportRect;
            }

            // Selection exists -> Find the screen with maximum overlap area
            let maxArea = 0;
            let bestScreenRect = root.viewportRect; // Fallback
            
            const sel = SelectionEditor.selection;

            for (let i = 0; i < Qt.application.screens.length; ++i) {
                const screen = Qt.application.screens[i];
                
                // Calculate intersection
                const x1 = Math.max(sel.x, screen.virtualX);
                const y1 = Math.max(sel.y, screen.virtualY);
                const x2 = Math.min(sel.x + sel.width, screen.virtualX + screen.width);
                const y2 = Math.min(sel.y + sel.height, screen.virtualY + screen.height);

                if (x2 > x1 && y2 > y1) {
                    const area = (x2 - x1) * (y2 - y1);
                    if (area > maxArea) {
                        maxArea = area;
                        bestScreenRect = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height);
                    }
                }
            }
            return bestScreenRect;
        }

        function constrainToRect(proposedX, itemWidth, boundaryRect, padding) {
            const minX = boundaryRect.x + padding;
            const maxX = boundaryRect.x + boundaryRect.width - itemWidth - padding;
            return Math.max(minX, Math.min(proposedX, maxX));
        }
            

        // Magnifier
        Loader {
            id: magnifierLoader
            readonly property bool idleLoupeActive: !SpectacleCore.videoMode
                && SelectionEditor.selection.empty
                && root.containsMouse
                && !mtbHoverHandler.hovered
                && !optionsMenuButton.menu.visible
                && !screenshotModeButton.menu.visible
                && !recordingModeButton.menu.visible
                && !ExportMenu.visible
                && !HelpMenu.visible
            readonly property point targetPoint: {
                if (idleLoupeActive || SelectionEditor.magnifierLocation === SelectionEditor.FollowMouse) {
                    return SelectionEditor.mousePosition
                } else {
                    let x = -width
                    let y = -height
                    if (SelectionEditor.magnifierLocation === SelectionEditor.TopLeft
                        || SelectionEditor.magnifierLocation === SelectionEditor.Left
                        || SelectionEditor.magnifierLocation === SelectionEditor.BottomLeft) {
                        x = SelectionEditor.selection.left
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.TopRight
                        || SelectionEditor.magnifierLocation === SelectionEditor.Right
                        || SelectionEditor.magnifierLocation === SelectionEditor.BottomRight) {
                        x = SelectionEditor.selection.right
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.Top
                        || SelectionEditor.magnifierLocation === SelectionEditor.Bottom) {
                        if (SelectionEditor.dragLocation !== SelectionEditor.None) {
                            x = SelectionEditor.mousePosition.x
                        } else {
                            x = SelectionEditor.selection.horizontalCenter
                        }
                    }
                    if (SelectionEditor.magnifierLocation === SelectionEditor.TopLeft
                        || SelectionEditor.magnifierLocation === SelectionEditor.Top
                        || SelectionEditor.magnifierLocation === SelectionEditor.TopRight) {
                        y = SelectionEditor.selection.top
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.BottomLeft
                        || SelectionEditor.magnifierLocation === SelectionEditor.Bottom
                        || SelectionEditor.magnifierLocation === SelectionEditor.BottomRight) {
                        y = SelectionEditor.selection.bottom
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.Left
                        || SelectionEditor.magnifierLocation === SelectionEditor.Right) {
                        if (SelectionEditor.dragLocation !== SelectionEditor.None) {
                            y = SelectionEditor.mousePosition.y
                        } else {
                            y = SelectionEditor.selection.verticalCenter
                        }
                    }
                    return Qt.point(x, y)
                }
            }
            readonly property rect rect: {
                let margin = Kirigami.Units.gridUnit
                let x = targetPoint.x + margin
                let y = targetPoint.y + margin
                if (SelectionEditor.magnifierLocation !== SelectionEditor.FollowMouse) {
                    if (SelectionEditor.magnifierLocation === SelectionEditor.TopLeft
                        || SelectionEditor.magnifierLocation === SelectionEditor.Left
                        || SelectionEditor.magnifierLocation === SelectionEditor.BottomLeft) {
                        x = targetPoint.x - width - margin
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.TopRight
                        || SelectionEditor.magnifierLocation === SelectionEditor.Right
                        || SelectionEditor.magnifierLocation === SelectionEditor.BottomRight) {
                        x = targetPoint.x + margin
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.Top
                        || SelectionEditor.magnifierLocation === SelectionEditor.Bottom) {
                        x = targetPoint.x - width / 2
                    }

                    if (SelectionEditor.magnifierLocation === SelectionEditor.TopLeft
                        || SelectionEditor.magnifierLocation === SelectionEditor.Top
                        || SelectionEditor.magnifierLocation === SelectionEditor.TopRight) {
                        y = targetPoint.y - width - margin
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.BottomLeft
                        || SelectionEditor.magnifierLocation === SelectionEditor.Bottom
                        || SelectionEditor.magnifierLocation === SelectionEditor.BottomRight) {
                        y = targetPoint.y + margin
                    } else if (SelectionEditor.magnifierLocation === SelectionEditor.Left
                        || SelectionEditor.magnifierLocation === SelectionEditor.Right) {
                        y = targetPoint.y - height / 2
                    }
                }
                return Geometry.rectBounded(dprRound(x), dprRound(y), width, height, SelectionEditor.screensRect)
            }
            x: rect.x
            y: rect.y
            z: 100
            visible: active
                && (idleLoupeActive || (SelectionEditor.showMagnifier && SelectionEditor.magnifierLocation !== SelectionEditor.None))
                && Geometry.rectIntersects(rect, root.viewportRect)
            active: !SpectacleCore.videoMode
                && annotationsLoader.item !== null
                && (root.document?.tool.isNoTool ?? false)
                && (idleLoupeActive || Settings.showMagnifier !== Settings.ShowMagnifierNever)
            sourceComponent: Magnifier {
                viewport: annotationsLoader.item
                targetPoint: magnifierLoader.targetPoint
                sampledColor: SpectacleCore.sampleCaptureColor(magnifierLoader.targetPoint)
                showColorInfo: magnifierLoader.idleLoupeActive || SelectionEditor.dragLocation === SelectionEditor.None
            }
        }

        AnimatedLoader {
            id: sizeBadgeLoader
            z: 100
            animationDuration: Settings.reduceUiMotion ? 0 : 150
            state: !SelectionEditor.selection.empty
                && !SpectacleCore.videoPlatform.isRecording
                && Geometry.rectIntersects(root.viewportRect, SelectionEditor.selection.rect)
                ? "active" : "inactive"
            active: !SelectionEditor.selection.empty || visible
            height: {
                let h = dprRound(implicitHeight)
                return h + h % 2
            }
            width: dprCeil(implicitWidth)
            x: {
                const minX = root.viewportRect.x + 8
                const maxX = Math.max(minX, root.viewportRect.right - width - 8)
                return dprRound(Math.max(minX, Math.min(SelectionEditor.selection.left, maxX)))
            }
            y: {
                const aboveY = SelectionEditor.selection.top - height - 8
                if (aboveY >= root.viewportRect.y + 8) {
                    return dprRound(aboveY)
                }
                return dprRound(Math.min(root.viewportRect.bottom - height - 8,
                                         SelectionEditor.selection.top + 8))
            }
            sourceComponent: Rectangle {
                implicitWidth: cornerSizeLabel.implicitWidth + 20
                implicitHeight: cornerSizeLabel.implicitHeight + 8
                radius: height / 2
                color: Qt.rgba(20 / 255, 22 / 255, 26 / 255, 0.78)
                border.width: 1 / contextWindow.devicePixelRatio
                border.color: Qt.rgba(1, 1, 1, 0.16)
                SizeLabel {
                    id: cornerSizeLabel
                    anchors.centerIn: parent
                    size: root.rawSelectionSize
                    color: "#FFFFFF"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                }
            }
        }

        Connections {
            target: SelectionEditor.selection
            function onRectChanged() {
                if (!SelectionEditor.selection.empty) {
                    if (mainToolBar.rememberPosition) {
                        mainToolBar.z = 0
                        mainToolBar.rememberPosition = false
                    }
                    if (ftbLoader.item?.rememberPosition) {
                        ftbLoader.z = 0
                        ftbLoader.item.rememberPosition = false
                    }
                    if (atbLoader.item?.rememberPosition) {
                        atbLoader.z = 0
                        atbLoader.item.rememberPosition = false
                    }
                }
            }
        }

        // Main ToolBar
        FloatingToolBar {
            id: mainToolBar
            radius: height / 2
            // Reserve liquid layers for the annotation and finalizer panels after selection.
            backdrop: SelectionEditor.selection.empty ? imageBackdrop : null
            visionSourceItem: !SpectacleCore.videoMode ? annotationsLoader.item : null
            readonly property rect rect: Qt.rect(x, y, width, height)
            property bool rememberPosition: false
            property alias dragging: mtbDragHandler.active
            Binding on x {
                value: Math.max(root.viewportRect.x + mainToolBar.leftPadding, // min value
                        Math.min(dprRound(root.viewportRect.x + (root.width - mainToolBar.width) / 2),
                                root.viewportRect.x + root.width - mainToolBar.width - mainToolBar.rightPadding)) // max value
                when: screensRectItem.allowToolbars && !mainToolBar.rememberPosition
                restoreMode: Binding.RestoreNone
            }
            Binding on y {
                value: dprRound(root.viewportRect.y + root.height - mainToolBar.height - Math.max(mainToolBar.bottomPadding, Kirigami.Units.gridUnit * 2))
                when: screensRectItem.allowToolbars && !mainToolBar.rememberPosition
                restoreMode: Binding.RestoreNone
            }
            visible: opacity > 0 && !SpectacleCore.videoPlatform.isRecording
                && (SelectionEditor.selection.empty || SpectacleCore.videoMode)
            opacity: screensRectItem.allowToolbars
                && (mainToolBar.rememberPosition
                    || SelectionEditor.selection.empty
                    || (!Geometry.rectIntersects(mainToolBar.rect, ftbLoader.rect)
                        && !Geometry.rectIntersects(mainToolBar.rect, SelectionEditor.handlesRect)))
            Behavior on opacity {
                NumberAnimation {
                    duration: Settings.reduceUiMotion ? 0 : 150
                    easing.type: Easing.OutCubic
                }
            }
            scale: opacity > 0 ? 1.0 : 0.97
            Behavior on scale {
                NumberAnimation {
                    duration: Settings.reduceUiMotion ? 0 : 150
                    easing.type: Easing.OutCubic
                }
            }
            focusPolicy: Qt.NoFocus
            contentItem: ButtonGrid {
                spacing: parent.spacing
                Loader {
                    id: mtbImageVideoContentLoader
                    visible: SelectionEditor.selection.empty
                    active: visible
                    sourceComponent: SpectacleCore.videoMode ? videoToolBarComponent : imageMainToolBarComponent
                }
                ScreenshotModeMenuButton {
                    id: screenshotModeButton
                    focusPolicy: Qt.NoFocus
                    display: QQC.AbstractButton.IconOnly
                }
                RecordingModeMenuButton {
                    id: recordingModeButton
                    focusPolicy: Qt.NoFocus
                    display: QQC.AbstractButton.IconOnly
                }
                OptionsMenuButton {
                    id: optionsMenuButton
                    focusPolicy: Qt.NoFocus
                    display: QQC.AbstractButton.IconOnly
                }
            }

            HoverHandler {
                id: mtbHoverHandler
                target: mainToolBar
                margin: mainToolBar.padding
                cursorShape: enabled ?
                    (mtbDragHandler.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                    : undefined
            }
            DragHandler { // parent is contentItem and parent is a read-only property
                id: mtbDragHandler
                target: mainToolBar
                acceptedButtons: Qt.LeftButton
                margin: mainToolBar.padding
                xAxis.minimum: root.viewportRect.x
                xAxis.maximum: root.viewportRect.x + root.width - mainToolBar.width
                yAxis.minimum: root.viewportRect.y
                yAxis.maximum: root.viewportRect.y + root.height - mainToolBar.height
                onActiveChanged: if (active) {
                    mainToolBar.z = 2
                    atbLoader.z = atbLoader.z > ftbLoader.z ? 1 : 0
                    ftbLoader.z = atbLoader.z < ftbLoader.z ? 1 : 0
                    if (!mainToolBar.rememberPosition) {
                        mainToolBar.rememberPosition = true
                    }
                }
            }
        }

        Component {
            id: imageMainToolBarComponent
            ButtonGrid {
                spacing: 0
                ToolButton {
                    display: QQC.AbstractButton.IconOnly
                    visible: action.enabled
                    action: AcceptAction {}
                }
                ToolButton {
                    display: QQC.AbstractButton.IconOnly
                    visible: action.enabled
                    action: CancelAction {}
                }
                ToolButton {
                    display: TtToolButton.IconOnly
                    visible: action.enabled
                    action: SaveAction {}
                }
                ToolButton {
                    display: TtToolButton.IconOnly
                    visible: action.enabled
                    action: SaveAsAction {}
                }
                ToolButton {
                    display: TtToolButton.IconOnly
                    visible: action.enabled
                    action: CopyImageAction {}
                }
                 
                ToolButton {
                    display: TtToolButton.IconOnly
                    visible: !SpectacleCore.videoMode && SpectacleCore.ocrAvailable
                    action: OcrAction {}
                }
                 
                Item { implicitWidth: Kirigami.Units.mediumSpacing; implicitHeight: 1 }
                ExportMenuButton {
                    focusPolicy: Qt.NoFocus
                    display: QQC.AbstractButton.IconOnly
                }
            }
        }
        Component {
            id: imageFinalizerToolBarComponent
            ButtonGrid {
                spacing: 4
                ToolButton {
                    objectName: "nkshotCapturePin"
                    visible: !SpectacleCore.videoMode
                    display: QQC.AbstractButton.IconOnly
                    symbol: "window-pin"
                    text: i18nc("@action pin selection on screen", "Pin")
                    onClicked: contextWindow.pinSelection()
                }
                ToolButton {
                    visible: action.enabled
                    display: QQC.AbstractButton.IconOnly
                    action: CopyImageAction {}
                }
                ToolButton {
                    visible: action.enabled
                    display: QQC.AbstractButton.IconOnly
                    action: SaveAction {}
                }
                ToolButton {
                    id: captureMoreButton
                    display: QQC.AbstractButton.IconOnly
                    text: i18nc("@action", "More")
                    symbol: "view-more-symbolic"
                    onClicked: captureMoreMenu.popup()
                    CaptureMenu {
                        id: captureMoreMenu
                        objectName: "nkshotCaptureMoreMenu"
                        CaptureMenuItem { action: SaveAsAction {} }
                        CaptureMenuItem {
                            visible: SpectacleCore.ocrAvailable
                            height: visible ? implicitHeight : 0
                            action: OcrAction {}
                        }
                        CaptureMenuItem {
                            text: i18nc("@action", "Export")
                            icon.name: "document-share"
                            onTriggered: Qt.callLater(function() { ExportMenu.popup(captureMoreButton) })
                        }
                        QQC.MenuSeparator { contentItem: Rectangle { implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.16) } }
                        CaptureMenuItem {
                            text: i18nc("@action", "New Screenshot")
                            icon.name: "camera-photo"
                            onTriggered: Qt.callLater(function() { screenshotModeButton.menu.popup(captureMoreButton) })
                        }
                        CaptureMenuItem {
                            text: i18nc("@action", "New Recording")
                            icon.name: "camera-video"
                            enabled: SpectacleCore.videoPlatform.supportedRecordingModes !== VideoPlatform.NoRecordingModes
                            onTriggered: Qt.callLater(function() { recordingModeButton.menu.popup(captureMoreButton) })
                        }
                        CaptureMenuItem {
                            text: i18nc("@action", "Options")
                            icon.name: "configure"
                            onTriggered: Qt.callLater(function() { optionsMenuButton.menu.popup(captureMoreButton) })
                        }
                    }
                }
                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 18
                    radius: 0.5
                    color: Qt.rgba(1, 1, 1, 0.22)
                }
                ToolButton {
                    objectName: "nkshotCaptureCancel"
                    visible: action.enabled
                    display: QQC.AbstractButton.IconOnly
                    action: CancelAction {}
                }
                ToolButton {
                    objectName: "nkshotCaptureDone"
                    visible: action.enabled
                    primaryAction: true
                    display: QQC.AbstractButton.IconOnly
                    action: AcceptAction {}
                    text: i18nc("@action finish screenshot selection", "Done")
                }
            }
        }
        Component {
            id: videoToolBarComponent
            ButtonGrid {
                spacing: 0
                ToolBarSizeLabel {}
                ToolButton {
                    display: QQC.AbstractButton.IconOnly
                    visible: action.enabled
                    action: RecordAction {}
                }
                ToolButton {
                    display: QQC.AbstractButton.IconOnly
                    visible: action.enabled
                    action: CancelAction {}
                }
            }
        }

        Loader {
            id: atbLoader
            readonly property rect rect: Qt.rect(x, y, width, height)
            visible: annotationsLoader.visible
            active: visible
            z: 2
            sourceComponent: FloatingToolBar {
                id: annotationsToolBar
                radius: Math.min(width, height) / 2
                visionSourceItem: !SpectacleCore.videoMode ? annotationsLoader.item : null
                readonly property bool extraMenuVisible: annotationsContents.extraMenuVisible
                property bool rememberPosition: false

                readonly property rect bounds: screensRectItem.getDominantScreenRect()

                readonly property bool placeOnRight: {
                    const spaceRight = bounds.right - SelectionEditor.handlesRect.right
                    const spaceLeft = SelectionEditor.handlesRect.left - bounds.left
                    return spaceRight >= width + 18 || spaceRight >= spaceLeft
                }
                property alias dragging: dragHandler.active
                readonly property bool optionsPopoverVisible: otbLoader.item?.contentItem?.hasOpenPopover ?? false
                visible: opacity > 0
                opacity: screensRectItem.allowToolbars && Geometry.rectIntersects(atbLoader.rect, root.viewportRect)
                Behavior on opacity {
                    NumberAnimation {
                        duration: Settings.reduceUiMotion ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                }
                scale: opacity > 0 ? 1.0 : 0.97
                Behavior on scale {
                    NumberAnimation {
                        duration: Settings.reduceUiMotion ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                }
                // Can't use layer.enabled to improve opacity animation because
                // that makes the options toolbar invisible
                focusPolicy: Qt.NoFocus
                contentItem: AnnotationsToolBarContents {
                    editorDocument: SpectacleCore.annotationDocument
                    id: annotationsContents
                    paletteMode: true
                    essentialsOnly: true
                    showUndoRedo: (root.document?.undoStackDepth ?? 0) > 0 || (root.document?.redoStackDepth ?? 0) > 0
                    flow: SelectionEditor.selection.empty ? Grid.LeftToRight : Grid.TopToBottom
                    spacing: 4
                    displayMode: QQC.AbstractButton.IconOnly
                    buttonFocusPolicy: Qt.NoFocus
                    isFullscreenCapture: true
                }

                Binding {
                    property: "x"
                    target: atbLoader
                    value: {
                        if (SelectionEditor.selection.empty) {
                            const v = (root.width - annotationsToolBar.width) / 2 + root.viewportRect.x
                            return screensRectItem.constrainToRect(
                                dprRound(v),
                                annotationsToolBar.width,
                                annotationsToolBar.bounds,
                                annotationsToolBar.leftPadding
                            )
                        }
                        const v = annotationsToolBar.placeOnRight
                            ? SelectionEditor.handlesRect.right + 10
                            : SelectionEditor.handlesRect.left - annotationsToolBar.width - 10
                        return screensRectItem.constrainToRect(
                            dprRound(v),
                            annotationsToolBar.width,
                            annotationsToolBar.bounds,
                            8
                        )
                    }
                    when: screensRectItem.allowToolbars && !annotationsToolBar.rememberPosition
                    restoreMode: Binding.RestoreNone
                }
                Binding {
                    property: "y"
                    target: atbLoader
                    value: {
                        if (SelectionEditor.selection.empty) {
                            return dprRound(root.viewportRect.y + annotationsToolBar.topPadding)
                        }
                        const v = SelectionEditor.selection.verticalCenter - annotationsToolBar.height / 2
                        const minY = annotationsToolBar.bounds.top + 8
                        const maxY = Math.max(minY, annotationsToolBar.bounds.bottom - annotationsToolBar.height - 8)
                        return Math.max(minY, Math.min(dprRound(v), maxY))
                    }
                    when: screensRectItem.allowToolbars && !annotationsToolBar.rememberPosition
                    restoreMode: Binding.RestoreNone
                }

                HoverHandler {
                    enabled: dragHandler.enabled
                    target: annotationsToolBar
                    margin: annotationsToolBar.padding
                    cursorShape: enabled ?
                        (dragHandler.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                        : undefined
                }
                DragHandler { // parented to contentItem
                    id: dragHandler
                    target: atbLoader
                    acceptedButtons: Qt.LeftButton
                    margin: annotationsToolBar.padding
                    xAxis.minimum: root.viewportRect.x
                    xAxis.maximum: root.viewportRect.x + root.width - annotationsToolBar.width
                    yAxis.minimum: root.viewportRect.y
                    yAxis.maximum: root.viewportRect.y + root.height - annotationsToolBar.height
                    onActiveChanged: if (active) {
                        mainToolBar.z = mainToolBar.z > ftbLoader.z ? 1 : 0
                        atbLoader.z = 2
                        ftbLoader.z = mainToolBar.z < ftbLoader.z ? 1 : 0
                        if (!annotationsToolBar.rememberPosition) {
                            annotationsToolBar.rememberPosition = true
                        }
                    }
                }

                // HACK: Ugly fix for BUG: 515304 as Qt attempts to optimise —
                // if there are no children outside the bounds of the item, then
                // it won't handle any input outside its bounds, but this is
                // determined once only and does not update if say, a loader
                // child loaded, such as our otbLoader.
                // Might be be dropped if QTBUG-145591 is accepted & resolved.
                MouseArea {
                    parent: annotationsToolBar
                    // Be outside the parents bounds
                    x: -10
                    y: -10
                    width: 1
                    height: 1
                    // Meet the condition for handling pointer events
                    acceptedButtons: Qt.ExtraButton24
                }

                AnimatedLoader {
                    id: otbLoader
                    parent: annotationsToolBar
                    animationDuration: Settings.reduceUiMotion ? 0 : 150
                    readonly property bool optionsOnRight: {
                        const rightOk = atbLoader.x + annotationsToolBar.width + 8 + width <= annotationsToolBar.bounds.right - 8
                        const leftOk = atbLoader.x - 8 - width >= annotationsToolBar.bounds.left + 8
                        if (annotationsToolBar.placeOnRight) {
                            return rightOk || !leftOk
                        }
                        return !leftOk && rightOk
                    }
                    x: {
                        if (SelectionEditor.selection.empty) {
                            let targetX = annotationsContents.x
                            const checkedButton = annotationsContents.checkedButton
                            if (checkedButton) {
                                targetX += checkedButton.x + (checkedButton.width - width) / 2
                            }
                            return Math.max(0, Math.min(contextWindow.dprRound(targetX), parent.width - width))
                        }
                        return optionsOnRight ? annotationsToolBar.width + 8 : -width - 8
                    }
                    y: {
                        if (SelectionEditor.selection.empty) {
                            return annotationsToolBar.height + 8
                        }
                        let targetY = annotationsContents.y
                        const checkedButton = annotationsContents.checkedButton
                        if (checkedButton) {
                            targetY += checkedButton.y + (checkedButton.height - height) / 2
                        }
                        const minY = annotationsToolBar.bounds.top + 8 - atbLoader.y
                        const maxY = Math.max(minY, annotationsToolBar.bounds.bottom - 8 - height - atbLoader.y)
                        return Math.max(minY, Math.min(contextWindow.dprRound(targetY), maxY))
                    }
                    state: if (root.document?.tool.options !== AnnotationTool.NoOptions
                                || (root.document?.tool.type === AnnotationTool.SelectTool
                                    && root.document?.selectedItem.options !== AnnotationTool.NoOptions)
                    ) {
                        return "active"
                    } else {
                        return "inactive"
                    }
                    sourceComponent: FloatingToolBar {
                        radius: Math.min(width, height) / 2
                        visionSourceItem: !SpectacleCore.videoMode ? annotationsLoader.item : null
                        focusPolicy: Qt.NoFocus
                        contentItem: AnnotationOptionsToolBarContents {
                            editorDocument: SpectacleCore.annotationDocument
                            spacing: parent.spacing
                            displayMode: QQC.AbstractButton.IconOnly
                            buttonFocusPolicy: Qt.NoFocus
                        }
                    }
                }
            }
        }

        // Finalizer ToolBar
        Loader {
            id: ftbLoader
            readonly property rect rect: Qt.rect(x, y, width, height)
            visible: !SpectacleCore.videoPlatform.isRecording && !SelectionEditor.selection.empty
            active: visible
            sourceComponent: FloatingToolBar {
                id: toolBar
                radius: Math.min(width, height) / 2
                visionSourceItem: !SpectacleCore.videoMode ? annotationsLoader.item : null
                property bool rememberPosition: false
                property alias dragging: dragHandler.active

                readonly property rect bounds: SelectionEditor.selection.empty 
                    ? screensRectItem.getDominantScreenRect()
                    : screensRectItem.getScreenForEdge(SelectionEditor.selection.bottom)

                readonly property int valignment: {
                    const spaceBelow = bounds.bottom - SelectionEditor.handlesRect.bottom
                    const neededSpace = height + toolBar.topPadding
                    
                    if (SelectionEditor.selection.empty || spaceBelow >= neededSpace) {
                        return Qt.AlignBottom
                    } else {
                        return Qt.AlignTop
                    }
                }
                Binding {
                    property: "x"
                    target: ftbLoader
                    value: {
                        const v = SelectionEditor.selection.empty ? (root.width - toolBar.width) / 2 + root.viewportRect.x
                                                    : SelectionEditor.selection.horizontalCenter - toolBar.width / 2
                        return screensRectItem.constrainToRect(
                            dprRound(v), 
                            toolBar.width, 
                            toolBar.bounds, 
                            toolBar.leftPadding
                        );
                    }
                    when: screensRectItem.allowToolbars && !toolBar.rememberPosition
                    restoreMode: Binding.RestoreNone
                }
                Binding {
                    property: "y"
                    target: ftbLoader
                    value: {
                        let v = 0
                         
                        if (SelectionEditor.selection.empty) {
                            v = root.viewportRect.y + root.height - toolBar.height - toolBar.bottomPadding
                        } else if (toolBar.valignment & Qt.AlignBottom) {
                            v = SelectionEditor.handlesRect.bottom + toolBar.topPadding
                        } else if (toolBar.valignment & Qt.AlignTop) {
                            v = Math.min(SelectionEditor.selection.bottom, SelectionEditor.handlesRect.bottom - Kirigami.Units.gridUnit)
                                - toolBar.height - toolBar.bottomPadding
                        } else {
                            v = (toolBar.height / 2) - toolBar.parent.y
                        }

                        const minY = toolBar.bounds.top + toolBar.topPadding;
                        const maxY = toolBar.bounds.bottom - toolBar.height - toolBar.bottomPadding;
                        return Math.max(minY, Math.min(dprRound(v), maxY));
                    }
                    when: screensRectItem.allowToolbars && !toolBar.rememberPosition
                    restoreMode: Binding.RestoreNone
                }
                visible: opacity > 0
                opacity: screensRectItem.allowToolbars && Geometry.rectIntersects(ftbLoader.rect, root.viewportRect)
                Behavior on opacity {
                    NumberAnimation {
                        duration: Settings.reduceUiMotion ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                }
                scale: opacity > 0 ? 1.0 : 0.97
                Behavior on scale {
                    NumberAnimation {
                        duration: Settings.reduceUiMotion ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                }
                focusPolicy: Qt.NoFocus
                contentItem: Loader {
                    sourceComponent: SpectacleCore.videoMode ? videoToolBarComponent : imageFinalizerToolBarComponent
                }

                HoverHandler {
                    enabled: dragHandler.enabled
                    target: toolBar
                    margin: toolBar.padding
                    cursorShape: enabled ?
                        (dragHandler.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                        : undefined
                }
                DragHandler { // parent is contentItem and parent is a read-only property
                    id: dragHandler
                    target: ftbLoader
                    acceptedButtons: Qt.LeftButton
                    margin: toolBar.padding
                    xAxis.minimum: root.viewportRect.x
                    xAxis.maximum: root.viewportRect.x + root.width - toolBar.width
                    yAxis.minimum: root.viewportRect.y
                    yAxis.maximum: root.viewportRect.y + root.height - toolBar.height
                    onActiveChanged: if (active) {
                        mainToolBar.z = mainToolBar.z > atbLoader.z ? 1 : 0
                        atbLoader.z = mainToolBar.z < atbLoader.z ? 1 : 0
                        ftbLoader.z = 2
                        if (!toolBar.rememberPosition) {
                            toolBar.rememberPosition = true
                        }
                    }
                }
            }
        }
    }

    // FIXME: This shortcut only exists here because spectacle interprets "Ctrl+Shift+,"
    // as "Ctrl+Shift+<" for some reason unless we use a QML Shortcut.
    Shortcut {
        sequences: [StandardKey.Preferences]
        onActivated: contextWindow.showPreferencesDialog()
    }

    Connections {
        target: contextWindow
        function onVisibilityChanged(visibility) {
            if (visibility !== Window.Hidden && visibility !== Window.Minimized) {
                contextWindow.raise()
                if (root.containsMouse) {
                    contextWindow.requestActivate()
                }
            }
        }
    }
}

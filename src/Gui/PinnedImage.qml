// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Window
import Kos.Ui as Kos
import org.kde.spectacle.private

QQC.Pane {
    id: root
    padding: 0
    palette.windowText: Kos.AppTheme.paletteText
    palette.text: Kos.AppTheme.paletteText
    palette.buttonText: Kos.AppTheme.paletteText
    readonly property real dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : 1)
    readonly property real cornerRadius: pinnedWindow.comparisonPin ? 14 : 0
    readonly property int frameInset: pinnedWindow.comparisonPin ? 10 : 0
    readonly property color borderColor: Kos.AppTheme.dark ? "#3C424F" : "#CBD2DC"
    readonly property color frameColor: Qt.rgba(1, 1, 1, Kos.AppTheme.dark ? 0.30 : 0.46)
    property bool showResizeIntro: false
    property bool resizing: false
    property real pinOpacity: 1.0
    property string hudText: ""
    readonly property int cornerHitSize: 28

    function showHud(text) {
        root.hudText = text
        hudTimer.restart()
    }

    function openContextMenuAt(xPos, yPos) {
        const px = Math.max(8, Math.min(xPos, root.width - pinContextMenu.width - 8))
        const py = Math.max(8, Math.min(yPos, root.height - pinContextMenu.height - 8))
        pinContextMenu.popup(root, px, py)
    }

    Timer {
        id: hudTimer
        interval: 1200
        onTriggered: root.hudText = ""
    }

    Connections {
        target: pinnedWindow
        function onComparisonPinChanged() {
            root.showResizeIntro = pinnedWindow.comparisonPin
            if (root.showResizeIntro)
                resizeIntro.restart()
        }
    }

    Timer {
        id: resizeIntro
        interval: 3000
        onTriggered: root.showResizeIntro = false
    }

    background: Item {
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.frameInset + 1
            radius: root.cornerRadius
            color: Kos.AppTheme.contentSecondaryBackground
            visible: !pinnedWindow.comparisonPin || GraphicsInfo.api === GraphicsInfo.Software
            antialiasing: true
        }
    }

    ContinuousCornerSurface {
        id: pinShadowCaster
        anchors.fill: viewport
        anchors.margins: 1
        radius: Math.max(0, root.cornerRadius - 1)
        color: Kos.AppTheme.dark ? "#1B1E24" : "#FFFFFF"
        visible: pinnedWindow.comparisonPin && !pinnedWindow.collapsed && GraphicsInfo.api !== GraphicsInfo.Software
        opacity: root.pinOpacity
        layer.enabled: visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowOpacity: 0.24
            shadowBlur: 0.65
            shadowVerticalOffset: 4
            blurMax: 14
        }
    }

    ContinuousCornerSurface {
        id: pinMask
        anchors.fill: viewport
        radius: root.cornerRadius
        color: "white"
        visible: false
        layer.enabled: viewport.layer.enabled
        layer.smooth: true
        layer.samples: 4
        layer.textureSize: Qt.size(Math.max(1, Math.round(width * root.dpr)), Math.max(1, Math.round(height * root.dpr)))
    }

    HoverHandler {
        id: rootHover
    }

    Flickable {
        id: viewport
        objectName: "nkshotPinViewport"
        anchors.fill: parent
        anchors.margins: root.frameInset
        visible: !pinnedWindow.collapsed
        clip: true
        opacity: root.pinOpacity
        layer.enabled: pinnedWindow.comparisonPin && GraphicsInfo.api !== GraphicsInfo.Software
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: pinMask
        }
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        property bool fitMode: true
        property bool widthMode: false
        property real manualScale: 1
        readonly property real fitScale: Math.min(pinnedWindow.comparisonPin ? Infinity : 1,
            width / Math.max(1, pinnedWindow.snapshotSize.width), height / Math.max(1, pinnedWindow.snapshotSize.height))
        readonly property real imageScale: fitMode ? fitScale
            : widthMode ? Math.min(1, width / Math.max(1, pinnedWindow.snapshotSize.width)) : manualScale
        contentWidth: Math.max(width, pinnedWindow.snapshotSize.width * imageScale)
        contentHeight: Math.max(height, pinnedWindow.snapshotSize.height * imageScale)

        function clampPosition() {
            contentX = Math.max(0, Math.min(contentX, contentWidth - width))
            contentY = Math.max(0, Math.min(contentY, contentHeight - height))
        }
        function fitImage() {
            widthMode = false
            fitMode = true
            contentX = 0
            contentY = 0
        }
        function fitWidth() {
            fitMode = false
            widthMode = true
            contentX = 0
            contentY = 0
        }
        function zoomTo(scale, anchorX, anchorY) {
            const oldScale = imageScale
            const pixelX = (contentX + anchorX - snapshot.x) / oldScale
            const pixelY = (contentY + anchorY - snapshot.y) / oldScale
            manualScale = Math.max(Math.min(fitScale, 0.1), Math.min(4, scale))
            fitMode = false
            widthMode = false
            contentX = pixelX * imageScale + snapshot.x - anchorX
            contentY = pixelY * imageScale + snapshot.y - anchorY
            clampPosition()
        }
        function zoomBy(factor) {
            zoomTo(imageScale * factor, width / 2, height / 2)
        }

        onWidthChanged: Qt.callLater(clampPosition)
        onHeightChanged: Qt.callLater(clampPosition)

        Image {
            id: snapshot
            objectName: "nkshotPinSnapshot"
            x: (viewport.contentWidth - width) / 2
            y: (viewport.contentHeight - height) / 2
            width: pinnedWindow.snapshotSize.width * viewport.imageScale
            height: pinnedWindow.snapshotSize.height * viewport.imageScale
            source: pinnedWindow.imageSource
            smooth: viewport.imageScale < 1
        }

        TapHandler {
            enabled: pinnedWindow.comparisonPin && !pinnedWindow.collapsed && !pinnedWindow.clickThrough
            onDoubleTapped: {
                viewport.fitImage()
                root.pinOpacity = 1.0
                root.showHud(i18nc("@action", "Fit to view") + " · " + Math.round(viewport.imageScale * 100) + "%")
            }
        }

        TapHandler {
            enabled: !pinnedWindow.collapsed && !pinnedWindow.clickThrough
            acceptedButtons: Qt.RightButton
            onTapped: eventPoint => root.openContextMenuAt(eventPoint.position.x + viewport.x, eventPoint.position.y + viewport.y)
        }

        WheelHandler {
            target: null
            onWheel: event => {
                const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y * 2
                if (delta === 0)
                    return
                if (pinnedWindow.comparisonPin && (event.modifiers & Qt.ControlModifier)) {
                    const step = delta > 0 ? 0.08 : -0.08
                    root.pinOpacity = Math.max(0.25, Math.min(1.0, root.pinOpacity + step))
                    root.showHud(i18nc("@info", "Opacity %1%", Math.round(root.pinOpacity * 100)))
                } else {
                    viewport.zoomTo(viewport.imageScale * Math.pow(1.2, delta / 120), event.x, event.y)
                    root.showHud(Math.round(viewport.imageScale * 100) + "%")
                }
            }
        }
    }

    Kos.LiquidBackdrop {
        id: pinBackdrop
        sourceItem: viewport
        registerAsDefault: false
        active: !root.resizing && !pinnedWindow.collapsed && !Kos.AppTheme.reduceTransparency && GraphicsInfo.api !== GraphicsInfo.Software
        blur: 0.35
        maximumTextureSize: 1024
    }

    Kos.LiquidActionButton {
        id: moveHandle
        objectName: "nkshotPinMove"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: root.frameInset + 8
        z: 5
        width: 26
        height: 26
        materialForm: false
        backdrop: pinBackdrop
        fillOpacity: 0.72
        iconOnly: true
        iconName: "hand_raised"
        iconSize: 13
        visible: pinnedWindow.comparisonPin && !pinnedWindow.collapsed && !pinnedWindow.clickThrough && (rootHover.hovered || grip.pressed)
        Accessible.name: i18nc("@action", "Move pinned image")
        Kos.KosToolTip { target: moveHandle; text: moveHandle.Accessible.name }

        MouseArea {
            id: grip
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            preventStealing: true
            property point pressPoint
            property bool systemMove: false
            onPressed: mouse => {
                pressPoint = Qt.point(mouse.x, mouse.y)
                systemMove = pinnedWindow.startPinMove()
            }
            onPositionChanged: mouse => {
                if (pressed && !systemMove) {
                    pinnedWindow.moveComparisonPin(mouse.x - pressPoint.x, mouse.y - pressPoint.y)
                }
            }
        }
    }

    ContinuousCornerSurface {
        anchors.fill: viewport
        z: 3
        visible: pinnedWindow.comparisonPin && !pinnedWindow.collapsed
        opacity: root.pinOpacity
        radius: root.cornerRadius
        borderWidth: 1
        color: root.borderColor
    }

    Repeater {
        model: pinnedWindow.comparisonPin ? 4 : 0
        delegate: MouseArea {
            id: corner
            required property int index
            readonly property bool fromLeft: index % 2 === 0
            readonly property bool fromTop: index < 2
            objectName: "nkshotPinResizeCorner" + index
            visible: !pinnedWindow.collapsed && !pinnedWindow.clickThrough
            anchors.left: fromLeft ? parent.left : undefined
            anchors.right: fromLeft ? undefined : parent.right
            anchors.top: fromTop ? parent.top : undefined
            anchors.bottom: fromTop ? undefined : parent.bottom
            width: root.cornerHitSize
            height: root.cornerHitSize
            z: 6

            Shape {
                objectName: "nkshotPinResizeHint" + corner.index
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true
                transform: Scale {
                    origin.x: corner.width / 2
                    origin.y: corner.height / 2
                    xScale: corner.fromLeft ? 1 : -1
                    yScale: corner.fromTop ? 1 : -1
                }
                visible: opacity > 0
                opacity: corner.containsMouse || corner.pressed || (corner.index === 2 && root.showResizeIntro) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }

                // A rounded bracket tracing the outside of the image, not an overlay button.
                ShapePath {
                    strokeColor: root.frameColor
                    strokeWidth: 5
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    PathSvg { path: "M 5 26 V 23 C 5 5 5 5 23 5 H 26" }
                }
            }

            hoverEnabled: true
            cursorShape: fromLeft === fromTop ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            preventStealing: true
            property point pressPoint
            onPressed: mouse => {
                pressPoint = Qt.point(mouse.x, mouse.y)
                root.resizing = true
                viewport.fitImage()
                pinnedWindow.beginComparisonResize()
            }
            onPositionChanged: mouse => {
                if (pressed)
                    pinnedWindow.resizeComparisonPin(fromLeft, fromTop, mouse.x - pressPoint.x, mouse.y - pressPoint.y)
            }
            onReleased: {
                root.resizing = false
                pinnedWindow.endComparisonResize()
            }
            onCanceled: {
                root.resizing = false
                pinnedWindow.endComparisonResize()
            }
        }
    }

    Kos.LiquidActionButtonGroup {
        id: pinActions
        objectName: "nkshotPinActions"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: root.frameInset + 8
        z: 5
        materialForm: false
        backdrop: pinBackdrop
        fillOpacity: pinnedWindow.comparisonPin ? 0.72 : Kos.LiquidStyle.controlFillOpacity
        buttonSize: pinnedWindow.comparisonPin ? 26 : Kos.LiquidStyle.toolbarButtonHeight
        iconSize: pinnedWindow.comparisonPin ? 13 : Kos.LiquidStyle.toolbarIconSize
        property bool copied: false
        opacity: !pinnedWindow.collapsed && !pinnedWindow.clickThrough && (rootHover.hovered || activeFocus) ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        icons: pinnedWindow.comparisonPin
            ? ["zoom_in", "zoom_out", copied ? "checkmark" : "square_on_square", "arrow_down_doc", "chevron_up", "xmark"]
            : ["pin", copied ? "checkmark" : "square_on_square", "arrow_down_doc", "xmark"]
        labels: pinnedWindow.comparisonPin
            ? [
                i18nc("@action", "Zoom In"),
                i18nc("@action", "Zoom Out"),
                copied ? i18nc("@info", "Copied") : i18nc("@action", "Copy"),
                i18nc("@action", "Save As…"),
                i18nc("@action", "Collapse to pill"),
                i18nc("@action", "Close")
            ]
            : [
                i18nc("@action", "Stay on Top"),
                copied ? i18nc("@info", "Copied") : i18nc("@action", "Copy"),
                i18nc("@action", "Save As…"),
                i18nc("@action", "Close")
            ]
        objectNames: pinnedWindow.comparisonPin
            ? ["nkshotPinZoomIn", "nkshotPinZoomOut", "nkshotPinCopy", "nkshotPinSave", "nkshotPinCollapse", "nkshotPinClose"]
            : ["nkshotPinTop", "nkshotPinCopy", "nkshotPinSave", "nkshotPinClose"]
        checkedActions: pinnedWindow.comparisonPin ? [] : [pinnedWindow.stayOnTop, false, false, false]
        onTriggered: index => {
            if (pinnedWindow.comparisonPin) {
                if (index === 0) {
                    viewport.zoomBy(1.25)
                    root.showHud(Math.round(viewport.imageScale * 100) + "%")
                } else if (index === 1) {
                    viewport.zoomBy(1 / 1.25)
                    root.showHud(Math.round(viewport.imageScale * 100) + "%")
                } else if (index === 2) {
                    pinnedWindow.copyImage()
                } else if (index === 3) {
                    pinnedWindow.saveAs()
                } else if (index === 4) {
                    pinnedWindow.collapsed = true
                } else if (index === 5) {
                    pinnedWindow.close()
                }
            } else {
                if (index === 0) {
                    pinnedWindow.stayOnTop = !pinnedWindow.stayOnTop
                } else if (index === 1) {
                    pinnedWindow.copyImage()
                } else if (index === 2) {
                    pinnedWindow.saveAs()
                } else if (index === 3) {
                    pinnedWindow.close()
                }
            }
        }
        Connections {
            target: pinnedWindow
            function onImageCopied() {
                pinActions.copied = true
                copyFeedback.restart()
            }
        }
        Timer {
            id: copyFeedback
            interval: 1800
            onTriggered: pinActions.copied = false
        }
    }

    Item {
        id: hudPill
        objectName: "nkshotPinHud"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.frameInset + 10
        z: 6
        implicitWidth: hudLabel.implicitWidth + 22
        implicitHeight: Math.max(26, hudLabel.implicitHeight + 10)
        opacity: root.hudText.length > 0 && !pinnedWindow.collapsed ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: Settings.reduceUiMotion ? 0 : 150; easing.type: Easing.OutCubic }
        }
        Kos.VisionGlass {
            anchors.fill: parent
            sourceItem: null
            radius: height / 2
            reduceTransparency: !Settings.useLiquidMaterial
        }
        QQC.Label {
            id: hudLabel
            anchors.centerIn: parent
            text: root.hudText
            textFormat: Text.PlainText
            font.pixelSize: 12
            font.weight: Font.Medium
            color: "#F5F7FA"
        }
    }

    Item {
        id: clickThroughExitPill
        objectName: "nkshotPinExitClickThrough"
        visible: pinnedWindow.comparisonPin && !pinnedWindow.collapsed && pinnedWindow.clickThrough
        x: Math.max(0, root.width - root.frameInset - 98)
        y: root.frameInset + 6
        width: 92
        height: 28
        z: 7
        Kos.VisionGlass {
            anchors.fill: parent
            sourceItem: null
            radius: height / 2
            reduceTransparency: !Settings.useLiquidMaterial
        }
        RowLayout {
            anchors.centerIn: parent
            spacing: 5
            Kos.VectorIcon {
                name: "eye_slash"
                size: 12
                color: "#F5F7FA"
            }
            QQC.Label {
                text: i18nc("@action", "Exit pass-through")
                textFormat: Text.PlainText
                font.pixelSize: 11
                font.weight: Font.Medium
                color: "#F5F7FA"
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                pinnedWindow.clickThrough = false
                root.pinOpacity = 1.0
            }
        }
    }

    Item {
        id: collapsedPill
        objectName: "nkshotPinCollapsedPill"
        visible: pinnedWindow.comparisonPin && pinnedWindow.collapsed
        anchors.fill: parent
        anchors.margins: 8
        z: 8
        Kos.VisionGlass {
            anchors.fill: parent
            sourceItem: null
            radius: height / 2
            reduceTransparency: !Settings.useLiquidMaterial
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 6
            Kos.VectorIcon {
                name: "pin"
                size: 12
                color: "#F5F7FA"
            }
            QQC.Label {
                Layout.fillWidth: true
                text: i18nc("@info", "Pinned")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 12
                font.weight: Font.Medium
                color: "#F5F7FA"
            }
            MouseArea {
                width: 18
                height: 18
                cursorShape: Qt.PointingHandCursor
                onClicked: pinnedWindow.close()
                Kos.VectorIcon {
                    anchors.centerIn: parent
                    name: "xmark"
                    size: 11
                    color: "#F5F7FA"
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            anchors.rightMargin: 28
            cursorShape: Qt.PointingHandCursor
            property point pressPoint
            property bool dragged: false
            property bool systemMove: false
            onPressed: mouse => {
                pressPoint = Qt.point(mouse.x, mouse.y)
                dragged = false
                systemMove = pinnedWindow.startPinMove()
            }
            onPositionChanged: mouse => {
                if (pressed && !systemMove && Math.hypot(mouse.x - pressPoint.x, mouse.y - pressPoint.y) >= 4) {
                    dragged = true
                    pinnedWindow.moveComparisonPin(mouse.x - pressPoint.x, mouse.y - pressPoint.y)
                }
            }
            onClicked: {
                if (!dragged) {
                    pinnedWindow.collapsed = false
                }
            }
        }
    }

    GlassMenu {
        id: pinContextMenu
        objectName: "nkshotPinContextMenu"
        smartPlacement: false
        width: Math.min(220, Math.max(176, root.width - 16))
        height: contentItem ? Math.min(contentItem.contentHeight + topPadding + bottomPadding, Math.max(80, root.height - 16)) : implicitHeight

        GlassMenuItem {
            text: i18nc("@action", "Actual size")
            icon.name: "zoom-in"
            onTriggered: {
                viewport.zoomTo(1, viewport.width / 2, viewport.height / 2)
                root.showHud("100%")
            }
        }
        GlassMenuItem {
            text: i18nc("@action", "Fit to view")
            icon.name: "zoom-out"
            onTriggered: {
                viewport.fitImage()
                root.showHud(i18nc("@action", "Fit to view") + " · " + Math.round(viewport.imageScale * 100) + "%")
            }
        }
        GlassMenuItem {
            text: i18nc("@action", "Extract text")
            icon.name: "document-scan"
            enabled: !pinnedWindow.extractingText
            onTriggered: pinnedWindow.extractText()
        }
        GlassMenuItem {
            text: i18nc("@action", "Edit in NkShot…")
            icon.name: "document-edit"
            onTriggered: pinnedWindow.editCopy()
        }
        QQC.MenuSeparator {
            visible: pinnedWindow.comparisonPin
            height: visible ? implicitHeight : 0
        }
        GlassMenu {
            id: opacitySubMenu
            title: i18nc("@action:menu", "Opacity")
            icon.name: "color-management"
            enabled: pinnedWindow.comparisonPin
            GlassMenuItem {
                text: "100%"
                checkable: true
                checked: Math.abs(root.pinOpacity - 1.0) < 0.03
                onTriggered: {
                    root.pinOpacity = 1.0
                    root.showHud(i18nc("@info", "Opacity %1%", 100))
                }
            }
            GlassMenuItem {
                text: "75%"
                checkable: true
                checked: Math.abs(root.pinOpacity - 0.75) < 0.03
                onTriggered: {
                    root.pinOpacity = 0.75
                    root.showHud(i18nc("@info", "Opacity %1%", 75))
                }
            }
            GlassMenuItem {
                text: "50%"
                checkable: true
                checked: Math.abs(root.pinOpacity - 0.5) < 0.03
                onTriggered: {
                    root.pinOpacity = 0.5
                    root.showHud(i18nc("@info", "Opacity %1%", 50))
                }
            }
            GlassMenuItem {
                text: "30%"
                checkable: true
                checked: Math.abs(root.pinOpacity - 0.3) < 0.03
                onTriggered: {
                    root.pinOpacity = 0.3
                    root.showHud(i18nc("@info", "Opacity %1%", 30))
                }
            }
        }
        GlassMenuItem {
            visible: pinnedWindow.comparisonPin
            height: visible ? implicitHeight : 0
            text: i18nc("@action", "Click-through mode")
            icon.name: "view-preview"
            onTriggered: {
                root.pinOpacity = Math.min(root.pinOpacity, 0.5)
                pinnedWindow.clickThrough = true
            }
        }
        GlassMenuItem {
            visible: pinnedWindow.comparisonPin
            height: visible ? implicitHeight : 0
            text: i18nc("@action", "Collapse to pill")
            symbol: "chevron_up"
            onTriggered: pinnedWindow.collapsed = true
        }
        QQC.MenuSeparator {}
        GlassMenuItem {
            text: i18nc("@action", "Copy")
            icon.name: "edit-copy"
            onTriggered: pinnedWindow.copyImage()
        }
        GlassMenuItem {
            text: i18nc("@action", "Save As…")
            icon.name: "document-save-as"
            onTriggered: pinnedWindow.saveAs()
        }
        GlassMenuItem {
            text: i18nc("@action", "Close")
            icon.name: "window-close"
            onTriggered: pinnedWindow.close()
        }
    }

    Rectangle {
        id: statusToast
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.frameInset + 10
        z: 5
        radius: height / 2
        color: Qt.alpha(Kos.AppTheme.contentBackground, 0.88)
        border.width: 1
        border.color: Kos.AppTheme.border
        implicitWidth: Math.min(parent.width - 24, saveStatus.implicitWidth + 20)
        implicitHeight: saveStatus.implicitHeight + 8
        visible: saveStatus.text.length > 0
        QQC.Label {
            id: saveStatus
            objectName: "nkshotPinSaveStatus"
            anchors.centerIn: parent
            width: Math.min(implicitWidth, statusToast.width - 20)
            elide: Text.ElideRight
            font.pixelSize: 12
            color: Kos.AppTheme.paletteText
            Connections {
                target: pinnedWindow
                function onSaveFinished(message, success) {
                    saveStatus.text = message
                    statusTimer.restart()
                }
            }
            Timer {
                id: statusTimer
                interval: 2200
                onTriggered: saveStatus.text = ""
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (pinnedWindow.clickThrough) {
                pinnedWindow.clickThrough = false
                root.pinOpacity = 1.0
            } else {
                pinnedWindow.close()
            }
        }
    }
    Shortcut { sequence: "Ctrl+0"; onActivated: { viewport.fitImage(); root.showHud(i18nc("@action", "Fit to view") + " · " + Math.round(viewport.imageScale * 100) + "%") } }
    Shortcut { sequence: "Ctrl+1"; onActivated: { viewport.zoomTo(1, viewport.width / 2, viewport.height / 2); root.showHud("100%") } }
    Shortcut { sequences: [StandardKey.ZoomIn]; onActivated: { viewport.zoomBy(1.25); root.showHud(Math.round(viewport.imageScale * 100) + "%") } }
    Shortcut { sequences: [StandardKey.ZoomOut]; onActivated: { viewport.zoomBy(1 / 1.25); root.showHud(Math.round(viewport.imageScale * 100) + "%") } }
    Shortcut { sequences: [StandardKey.Copy]; onActivated: pinnedWindow.copyImage() }
}

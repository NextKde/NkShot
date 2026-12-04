// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Effects
import QtQuick.Shapes
import Kos.Ui as Kos

QQC.Pane {
    id: root
    padding: 0
    palette.windowText: Kos.AppTheme.paletteText
    palette.text: Kos.AppTheme.paletteText
    palette.buttonText: Kos.AppTheme.paletteText
    readonly property real cornerRadius: pinnedWindow.comparisonPin ? pinMask.radius : 0
    readonly property int frameInset: pinnedWindow.comparisonPin ? 11 : 0
    readonly property color frameColor: Qt.rgba(1, 1, 1, Kos.AppTheme.dark ? 0.30 : 0.46)
    property bool showResizeIntro: false
    readonly property int cornerHitSize: 30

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
        ContinuousCornerSurface {
            anchors.fill: parent
            anchors.margins: root.frameInset
            radius: root.cornerRadius
            color: Kos.AppTheme.contentSecondaryBackground
        }
    }

    ContinuousCornerSurface {
        id: pinMask
        anchors.fill: viewport
        visible: false
        layer.enabled: viewport.layer.enabled
    }

    HoverHandler {
        id: rootHover
    }

    Flickable {
        id: viewport
        objectName: "nkshotPinViewport"
        anchors.fill: parent
        anchors.margins: root.frameInset
        clip: true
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
            enabled: pinnedWindow.comparisonPin
            onDoubleTapped: viewport.fitImage()
        }

        WheelHandler {
            target: null
            onWheel: event => viewport.zoomTo(
                viewport.imageScale * Math.pow(1.2, event.angleDelta.y / 120), event.x, event.y)
        }
    }

    Kos.LiquidBackdrop {
        id: pinBackdrop
        sourceItem: viewport
        registerAsDefault: false
        active: !Kos.AppTheme.reduceTransparency && GraphicsInfo.api !== GraphicsInfo.Software
        blur: 0.35
        maximumTextureSize: 1024
    }

    Kos.LiquidActionButton {
        id: moveHandle
        objectName: "nkshotPinMove"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: root.frameInset + 7
        z: 4
        width: 28
        height: 28
        materialForm: false
        backdrop: pinBackdrop
        fillOpacity: 0.72
        iconOnly: true
        iconName: "hand_raised"
        iconSize: 14
        visible: pinnedWindow.comparisonPin && (rootHover.hovered || grip.pressed)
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

    Kos.LiquidActionButtonGroup {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: root.frameInset + 7
        z: 4
        visible: pinnedWindow.comparisonPin && (rootHover.hovered || activeFocus)
        materialForm: false
        backdrop: pinBackdrop
        fillOpacity: 0.72
        buttonSize: 28
        iconSize: 14
        icons: ["zoom_in", "zoom_out", "xmark"]
        labels: [i18nc("@action", "Zoom In"), i18nc("@action", "Zoom Out"), i18nc("@action", "Close")]
        objectNames: ["nkshotPinZoomIn", "nkshotPinZoomOut", "nkshotPinCloseComparison"]
        onTriggered: index => {
            if (index === 0) {
                viewport.zoomBy(1.25)
            } else if (index === 1) {
                viewport.zoomBy(1 / 1.25)
            } else {
                pinnedWindow.close()
            }
        }
    }

    ContinuousCornerSurface {
        anchors.fill: viewport
        z: 3
        visible: pinnedWindow.comparisonPin
        radius: root.cornerRadius
        borderWidth: 5
        color: root.frameColor
    }

    Repeater {
        model: pinnedWindow.comparisonPin ? 4 : 0
        delegate: MouseArea {
            id: corner
            required property int index
            readonly property bool fromLeft: index % 2 === 0
            readonly property bool fromTop: index < 2
            objectName: "nkshotPinResizeCorner" + index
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
            onPressed: mouse => {
                viewport.fitImage()
                pinnedWindow.beginComparisonResize(mapToItem(root, mouse.x, mouse.y))
            }
            onPositionChanged: mouse => {
                if (pressed)
                    pinnedWindow.resizeComparisonPin(fromLeft, fromTop, mapToItem(root, mouse.x, mouse.y))
            }
        }
    }

    Kos.LiquidActionButtonGroup {
        id: pinActions
        objectName: "nkshotPinActions"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        z: 4
        materialForm: false
        backdrop: pinBackdrop
        property bool copied: false
        opacity: !pinnedWindow.comparisonPin && rootHover.hovered ? 1 : 0
        visible: !pinnedWindow.comparisonPin && opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutCubic
            }
        }
        icons: ["pin", copied ? "checkmark" : "square_on_square", "arrow_down_doc", "xmark"]
        labels: [
            i18nc("@action", "Stay on Top"),
            copied ? i18nc("@info", "Copied") : i18nc("@action", "Copy"),
            i18nc("@action", "Save As…"),
            i18nc("@action", "Close")
        ]
        objectNames: ["nkshotPinTop", "nkshotPinCopy", "nkshotPinSave", "nkshotPinClose"]
        checkedActions: [pinnedWindow.stayOnTop, false, false, false]
        onTriggered: index => {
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

    Rectangle {
        id: statusToast
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        z: 4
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

    Shortcut { sequence: "Escape"; onActivated: pinnedWindow.close() }
    Shortcut { sequence: "Ctrl+0"; onActivated: viewport.fitImage() }
    Shortcut { sequence: "Ctrl+1"; onActivated: viewport.zoomTo(1, viewport.width / 2, viewport.height / 2) }
    Shortcut { sequences: [StandardKey.ZoomIn]; onActivated: viewport.zoomBy(1.25) }
    Shortcut { sequences: [StandardKey.ZoomOut]; onActivated: viewport.zoomBy(1 / 1.25) }
    Shortcut { sequences: [StandardKey.Copy]; onActivated: pinnedWindow.copyImage() }
}

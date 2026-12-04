// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import Kos.Ui as Kos
import org.kde.spectacle.private

Item {
    id: root

    readonly property real dpr: Math.max(1, Window.window ? Window.window.devicePixelRatio : 1)
    property real entranceProgress: 0

    Component.onCompleted: {
        if (Settings.reduceUiMotion) {
            entranceProgress = 1
        } else {
            entrance.start()
        }
    }

    NumberAnimation {
        id: entrance
        target: root
        property: "entranceProgress"
        from: 0
        to: 1
        duration: 260
        easing.type: Easing.OutCubic
    }

    // Keep the Wayland layer surface anchored; animate only its contents.
    transformOrigin: Item.TopLeft
    scale: 0.88 + 0.12 * entranceProgress
    transform: Translate {
        x: -8 * (1 - root.entranceProgress)
        y: -8 * (1 - root.entranceProgress)
    }

    property real dismissOpacity: thumbnailWindow.dismissing ? 0 : 1
    opacity: entranceProgress * dismissOpacity
    Behavior on dismissOpacity {
        NumberAnimation {
            duration: Settings.reduceUiMotion ? 0 : 180
            easing.type: Easing.OutCubic
        }
    }
    onDismissOpacityChanged: {
        if (dismissOpacity === 0 && thumbnailWindow.dismissing) {
            thumbnailWindow.finishDismiss()
        }
    }

    HoverHandler {
        id: cardHover
        onHoveredChanged: thumbnailWindow.setHovered(hovered)
    }

    ContinuousCornerSurface {
        anchors.fill: card
        anchors.margins: 1
        radius: 13
        color: Kos.AppTheme.dark ? "#1B1E24" : "#FFFFFF"
        visible: GraphicsInfo.api !== GraphicsInfo.Software
        layer.enabled: visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowOpacity: 0.22
            shadowBlur: 0.6
            shadowVerticalOffset: 3
            blurMax: 12
        }
    }

    Item {
        id: card
        anchors.fill: parent
        anchors.margins: 10

        Item {
            id: imageLayer
            anchors.fill: parent

            ContinuousCornerSurface {
                id: thumbMask
                anchors.fill: parent
                radius: 14
                color: "white"
                visible: false
                layer.enabled: thumbImg.layer.enabled
                layer.smooth: true
                layer.samples: 4
                layer.textureSize: Qt.size(Math.max(1, Math.round(width * root.dpr)), Math.max(1, Math.round(height * root.dpr)))
            }

            Image {
                id: thumbImg
                anchors.fill: parent
                source: thumbnailWindow.imageSource
                fillMode: Image.PreserveAspectCrop
                smooth: true
                layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: thumbMask
                }
            }
        }

        ContinuousCornerSurface {
            anchors.fill: parent
            z: 1
            radius: 14
            borderWidth: 1
            color: Kos.AppTheme.dark ? "#3C424F" : "#CBD2DC"
        }

        MouseArea {
            anchors.fill: parent
            property real pressX: 0
            property real pressY: 0
            property bool dragStarted: false
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            onPressed: mouse => {
                pressX = mouse.x
                pressY = mouse.y
                dragStarted = false
            }
            onPositionChanged: mouse => {
                if (pressed && !dragStarted && Math.hypot(mouse.x - pressX, mouse.y - pressY) >= 6) {
                    dragStarted = true
                    thumbnailWindow.startDrag()
                }
            }
            onClicked: {
                if (!dragStarted) {
                    thumbnailWindow.openViewer()
                }
            }
        }

        Kos.LiquidBackdrop {
            id: thumbBackdrop
            sourceItem: imageLayer
            registerAsDefault: false
            active: !Kos.AppTheme.reduceTransparency && GraphicsInfo.api !== GraphicsInfo.Software
            blur: 0.35
            maximumTextureSize: 512
        }

        Kos.LiquidActionButton {
            objectName: "nkshotThumbPin"
            anchors.top: parent.top
            anchors.right: dismissButton.left
            anchors.topMargin: 8
            anchors.rightMargin: 4
            z: 2
            materialForm: false
            backdrop: thumbBackdrop
            fillOpacity: 0.62
            shadowEnabled: true
            iconOnly: true
            iconName: "pin"
            iconSize: 14
            iconColor: Kos.AppTheme.dark ? "#F5F7FA" : "#14161A"
            implicitHeight: 28
            enabled: cardHover.hovered && !thumbnailWindow.dismissing
            opacity: cardHover.hovered ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: Settings.reduceUiMotion ? 0 : 140; easing.type: Easing.OutCubic }
            }
            Accessible.name: i18nc("@action", "Pin screenshot")
            Kos.KosToolTip { target: parent; text: parent.Accessible.name }
            onClicked: thumbnailWindow.pinImage()
        }

        Kos.LiquidActionButton {
            id: dismissButton
            objectName: "nkshotThumbDismiss"
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 8
            z: 2
            materialForm: false
            backdrop: thumbBackdrop
            fillOpacity: 0.62
            shadowEnabled: true
            iconOnly: true
            iconName: "xmark"
            iconSize: 14
            iconColor: Kos.AppTheme.dark ? "#F5F7FA" : "#14161A"
            implicitHeight: 28
            enabled: cardHover.hovered
            opacity: cardHover.hovered ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
            Accessible.name: i18nc("@action", "Dismiss thumbnail")
            onClicked: thumbnailWindow.dismiss()
        }

        Kos.LiquidActionButton {
            objectName: "nkshotThumbCopy"
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 8
            z: 2
            materialForm: false
            backdrop: thumbBackdrop
            fillOpacity: 0.62
            shadowEnabled: true
            iconOnly: true
            iconName: thumbnailWindow.copied ? "checkmark" : "square_on_square"
            iconSize: 14
            iconColor: Kos.AppTheme.dark ? "#F5F7FA" : "#14161A"
            implicitHeight: 28
            enabled: cardHover.hovered
            opacity: cardHover.hovered ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
            Accessible.name: i18nc("@action", "Copy screenshot")
            onClicked: thumbnailWindow.copyImage()
        }

        Item {
            id: statusPill
            visible: thumbnailWindow.statusText.length > 0
            z: 2
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 8
            implicitWidth: statusRow.implicitWidth + 16
            implicitHeight: Math.max(24, statusRow.implicitHeight + 8)

            Kos.VisionGlass {
                anchors.fill: parent
                sourceItem: null
                radius: height / 2
                reduceTransparency: !Settings.useLiquidMaterial
            }

            RowLayout {
                id: statusRow
                anchors.centerIn: parent
                spacing: 5
                Kos.VectorIcon {
                    name: "checkmark"
                    size: 11
                    color: "#F5F7FA"
                }
                QQC.Label {
                    text: thumbnailWindow.statusText
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: "#F5F7FA"
                }
            }
        }
    }
}

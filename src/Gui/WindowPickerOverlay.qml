// SPDX-FileCopyrightText: 2026 NkShot Contributors
// SPDX-License-Identifier: GPL-3.0-only

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.spectacle.private

Item {
    id: root
    focus: true

    Keys.onEscapePressed: pickerController.cancel()

    readonly property rect rawRect: pickerController.hoveredRect
    readonly property int interLeft: Math.max(screenGeometry.x, rawRect.x)
    readonly property int interTop: Math.max(screenGeometry.y, rawRect.y)
    readonly property int interRight: Math.min(screenGeometry.x + screenGeometry.width, rawRect.x + rawRect.width)
    readonly property int interBottom: Math.min(screenGeometry.y + screenGeometry.height, rawRect.y + rawRect.height)
    readonly property rect localRect: Qt.rect(
        interLeft - screenGeometry.x,
        interTop - screenGeometry.y,
        Math.max(0, interRight - interLeft),
        Math.max(0, interBottom - interTop)
    )
    readonly property bool hasHighlight: pickerController.hoveredUuid.length > 0
        && localRect.width > 0 && localRect.height > 0

    // Surrounding dim mask keeps the hovered window bright and unmistakable.
    Rectangle {
        anchors.fill: parent
        visible: !root.hasHighlight
        color: Qt.rgba(0, 0, 0, 0.34)
    }

    Item {
        anchors.fill: parent
        visible: root.hasHighlight

        Rectangle {
            x: 0
            y: 0
            width: parent.width
            height: Math.max(0, highlightFrame.y)
            color: Qt.rgba(0, 0, 0, 0.34)
        }
        Rectangle {
            x: 0
            y: highlightFrame.y + highlightFrame.height
            width: parent.width
            height: Math.max(0, parent.height - (highlightFrame.y + highlightFrame.height))
            color: Qt.rgba(0, 0, 0, 0.34)
        }
        Rectangle {
            x: 0
            y: highlightFrame.y
            width: Math.max(0, highlightFrame.x)
            height: highlightFrame.height
            color: Qt.rgba(0, 0, 0, 0.34)
        }
        Rectangle {
            x: highlightFrame.x + highlightFrame.width
            y: highlightFrame.y
            width: Math.max(0, parent.width - (highlightFrame.x + highlightFrame.width))
            height: highlightFrame.height
            color: Qt.rgba(0, 0, 0, 0.34)
        }
    }

    Rectangle {
        id: highlightFrame
        visible: root.hasHighlight
        x: root.localRect.x
        y: root.localRect.y
        width: root.localRect.width
        height: root.localRect.height
        radius: 10
        color: Qt.alpha(Kos.AppTheme.accent, 0.08)
        border.width: 2.5
        border.color: Kos.AppTheme.accent

        Behavior on x { NumberAnimation { duration: Settings.reduceUiMotion ? 0 : 110; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Settings.reduceUiMotion ? 0 : 110; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: Settings.reduceUiMotion ? 0 : 110; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: Settings.reduceUiMotion ? 0 : 110; easing.type: Easing.OutCubic } }
    }

    Item {
        id: windowBadge
        visible: root.hasHighlight
        z: 2
        implicitWidth: Math.min(root.width - 32, badgeRow.implicitWidth + 24)
        implicitHeight: Math.max(30, badgeRow.implicitHeight + 10)
        x: Math.max(16, Math.min(highlightFrame.x + (highlightFrame.width - width) / 2, root.width - width - 16))
        y: Math.max(hintCapsule.y + hintCapsule.height + 10,
                    Math.min(highlightFrame.y + 10, root.height - height - 16))

        Kos.VisionGlass {
            anchors.fill: parent
            sourceItem: null
            radius: height / 2
            reduceTransparency: !Settings.useLiquidMaterial
        }

        RowLayout {
            id: badgeRow
            anchors.centerIn: parent
            width: Math.min(implicitWidth, windowBadge.width - 24)
            spacing: 7
            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: Kos.AppTheme.accent
                Layout.alignment: Qt.AlignVCenter
            }
            QQC.Label {
                id: badgeLabel
                Layout.fillWidth: true
                text: (pickerController.hoveredTitle.length > 0 ? pickerController.hoveredTitle : i18nc("@info", "Window"))
                    + " · " + root.rawRect.width + " × " + root.rawRect.height
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.pixelSize: 13
                font.weight: Font.Medium
                color: "#F5F7FA"
            }
        }
    }

    Item {
        id: hintCapsule
        z: 3
        anchors.top: parent.top
        anchors.topMargin: 20
        anchors.horizontalCenter: parent.horizontalCenter
        implicitWidth: hintRow.implicitWidth + 36
        implicitHeight: Math.max(36, hintRow.implicitHeight + 16)

        Kos.VisionGlass {
            anchors.fill: parent
            sourceItem: null
            radius: height / 2
            reduceTransparency: !Settings.useLiquidMaterial
        }

        RowLayout {
            id: hintRow
            anchors.centerIn: parent
            spacing: 8
            Kos.VectorIcon {
                name: "rectangle"
                size: 16
                color: "#F5F7FA"
            }
            QQC.Label {
                text: i18nc("@info", "Click a highlighted window to capture · Press Esc to cancel")
                textFormat: Text.PlainText
                font.pixelSize: 14
                font.weight: Font.Medium
                color: "#F5F7FA"
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 4
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.hasHighlight ? Qt.PointingHandCursor : Qt.CrossCursor
        onPositionChanged: mouse => pickerController.updatePointer(
            screenGeometry.x + mouse.x,
            screenGeometry.y + mouse.y
        )
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                pickerController.cancel()
            } else if (pickerController.hoveredUuid.length > 0) {
                pickerController.confirmSelection()
            }
        }
    }
}

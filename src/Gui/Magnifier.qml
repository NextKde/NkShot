/* SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-FileCopyrightText: 2023 Aleix Pol Gonzalez <aleixpol@kde.org>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC
import QtQuick.Effects
import Kos.Ui as Kos
import org.kde.kquickimageeditor

Item {
    id: root
    required property AnnotationViewport viewport
    required property point targetPoint
    property color sampledColor: "transparent"
    property bool showColorInfo: false
    property int factor: 4
    readonly property int lensSize: 33 * factor
    readonly property color crosshairColor: Qt.rgba(1, 1, 1, 0.45)
    readonly property real hairline: 1 / Screen.devicePixelRatio

    function hexString(c) {
        const toHex = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).toUpperCase().padStart(2, "0")
        return "#" + toHex(c.r) + toHex(c.g) + toHex(c.b)
    }

    implicitWidth: Math.max(lensSize, coordPill.width)
    implicitHeight: lensSize + coordPill.height + 6

    Item {
        id: lensContainer
        width: root.lensSize
        height: root.lensSize
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        FloatingBackground {
            anchors.fill: parent
            radius: width / 2
            color: Kos.AppTheme.contentBackground
            shadow.color: Qt.rgba(0, 0, 0, 0.22)
            shadow.size: 16
            shadow.yOffset: 4
        }

        Rectangle {
            id: lens
            anchors.fill: parent
            radius: width / 2
            clip: true
            color: "transparent"
            // Item.clip is rectangular; mask the sampled pixels and crosshair as a circle.
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: circleMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            ShaderEffectSource {
                anchors.fill: parent
                sourceItem: root.viewport
                // Preserve the odd-sized 33x33 pixel grid and its center-pixel offset.
                sourceRect: Qt.rect((root.targetPoint.x - root.viewport.viewportRect.x) - 16,
                                    (root.targetPoint.y - root.viewport.viewportRect.y) - 16,
                                    33, 33)
                smooth: false
            }

            Rectangle {
                id: center
                x: contextWindow.dprRound((parent.width - width) / 2)
                y: contextWindow.dprRound((parent.height - height) / 2)
                width: root.factor + 2
                height: root.factor + 2
                color: "transparent"
                border.width: root.hairline
                border.color: Qt.rgba(0, 0, 0, 0.85)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: root.hairline
                    color: "transparent"
                    border.width: root.hairline
                    border.color: Qt.rgba(1, 1, 1, 0.95)
                }
            }
            Rectangle { // top
                anchors.top: parent.top
                anchors.bottom: center.top
                x: contextWindow.dprRound((parent.width - width) / 2)
                width: root.hairline
                color: root.crosshairColor
            }
            Rectangle { // bottom
                anchors.bottom: parent.bottom
                anchors.top: center.bottom
                x: contextWindow.dprRound((parent.width - width) / 2)
                width: root.hairline
                color: root.crosshairColor
            }
            Rectangle { // left
                anchors.left: parent.left
                anchors.right: center.left
                y: contextWindow.dprRound((parent.height - height) / 2)
                height: root.hairline
                color: root.crosshairColor
            }
            Rectangle { // right
                anchors.right: parent.right
                anchors.left: center.right
                y: contextWindow.dprRound((parent.height - height) / 2)
                height: root.hairline
                color: root.crosshairColor
            }
        }
        Rectangle {
            id: circleMask
            width: lens.width
            height: lens.height
            radius: width / 2
            color: "white"
            visible: false
            layer.enabled: true
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: root.hairline
            border.color: Qt.rgba(0, 0, 0, 0.35)
            Rectangle {
                anchors.fill: parent
                anchors.margins: root.hairline
                radius: width / 2
                color: "transparent"
                border.width: root.hairline
                border.color: Qt.rgba(1, 1, 1, 0.55)
            }
        }
    }

    Rectangle {
        id: coordPill
        anchors.top: lensContainer.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: lensContainer.horizontalCenter
        implicitWidth: pillRow.implicitWidth + 16
        implicitHeight: pillRow.implicitHeight + 6
        width: implicitWidth
        height: implicitHeight
        radius: height / 2
        color: Qt.rgba(20 / 255, 22 / 255, 26 / 255, 0.84)
        border.width: root.hairline
        border.color: Qt.rgba(1, 1, 1, 0.18)

        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                visible: root.showColorInfo && root.sampledColor.a > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 10
                height: 10
                radius: 5
                color: root.sampledColor
                border.width: root.hairline
                border.color: Qt.rgba(1, 1, 1, 0.65)
            }

            QQC.Label {
                visible: root.showColorInfo && root.sampledColor.a > 0
                anchors.verticalCenter: parent.verticalCenter
                text: root.hexString(root.sampledColor)
                textFormat: Text.PlainText
                color: "#FFFFFF"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.family: "monospace"
                font.features: ({ "tnum": 1 })
            }

            QQC.Label {
                visible: root.showColorInfo && root.sampledColor.a > 0
                anchors.verticalCenter: parent.verticalCenter
                text: "·"
                textFormat: Text.PlainText
                color: Qt.rgba(1, 1, 1, 0.45)
                font.pixelSize: 11
            }

            QQC.Label {
                id: coordLabel
                anchors.verticalCenter: parent.verticalCenter
                text: `${Math.round(root.targetPoint.x * Screen.devicePixelRatio)}, ${Math.round(root.targetPoint.y * Screen.devicePixelRatio)}`
                textFormat: Text.PlainText
                color: root.showColorInfo && root.sampledColor.a > 0 ? Qt.rgba(1, 1, 1, 0.78) : "#FFFFFF"
                font.pixelSize: 11
                font.weight: Font.Medium
                font.features: ({ "tnum": 1 })
            }
        }
    }
}

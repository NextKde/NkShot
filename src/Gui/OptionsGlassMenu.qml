/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private

GlassMenu {
    id: root
    width: 280

    readonly property color sectionColor: visionHud ? Qt.rgba(1, 1, 1, 0.52) : Kos.AppTheme.mutedText
    readonly property color dividerColor: visionHud ? Qt.rgba(1, 1, 1, 0.16) : Kos.AppTheme.border

    component SectionHeader: QQC.Label {
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: root.sectionColor
        leftPadding: 10
        rightPadding: 10
        topPadding: 6
        bottomPadding: 2
    }

    component ToggleMenuItem: GlassMenuItem {
        checkable: true
        symbol: checked ? "dialog-ok" : ""
    }

    component MenuDivider: QQC.MenuSeparator {
        contentItem: Rectangle {
            implicitHeight: 1
            color: root.dividerColor
        }
    }

    SectionHeader {
        text: i18nc("@title:menu", "Screenshot Settings")
    }

    ToggleMenuItem {
        text: i18nc("@option:check for screenshots", "Include mouse pointer")
        checked: Settings.includePointer
        onTriggered: Settings.includePointer = checked
    }

    ToggleMenuItem {
        text: i18nc("@option:check", "Include window titlebar and borders")
        checked: Settings.includeDecorations
        onTriggered: Settings.includeDecorations = checked
    }

    ToggleMenuItem {
        text: i18nc("@option:check", "Include window shadow")
        enabled: Settings.includeDecorations
        checked: Settings.includeShadow
        onTriggered: Settings.includeShadow = checked
    }

    ToggleMenuItem {
        visible: SpectacleCore.imagePlatform.supportedGrabModes & ImagePlatform.TransientWithParent
        height: visible ? implicitHeight : 0
        text: i18nc("@option:check", "Capture the current pop-up only")
        checked: Settings.transientOnly
        onTriggered: Settings.transientOnly = checked
    }

    ToggleMenuItem {
        text: i18nc("@option:check", "Quit after manual Save or Copy")
        checked: Settings.quitAfterSaveCopyExport
        onTriggered: Settings.quitAfterSaveCopyExport = checked
    }

    ToggleMenuItem {
        visible: SpectacleCore.imagePlatform.supportedShutterModes & ImagePlatform.OnClick
        height: visible ? implicitHeight : 0
        text: i18nc("@option:check", "Capture On Click")
        checked: Settings.captureOnClick
        onTriggered: Settings.captureOnClick = checked
    }

    Item {
        implicitWidth: root.width - root.leftPadding - root.rightPadding
        implicitHeight: delayRow.implicitHeight + 8
        RowLayout {
            id: delayRow
            anchors.fill: parent
            anchors.leftMargin: 8 + Kirigami.Units.iconSizes.sizeForLabels + 6
            anchors.rightMargin: 8
            spacing: 8
            QQC.Label {
                text: i18nc("@label:spinbox", "Delay:")
                font.pixelSize: 13
                color: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
            }
            DelaySpinBox {
                id: delaySpinBox
                Layout.fillWidth: true
                implicitHeight: 28
                enabled: !(SpectacleCore.imagePlatform.supportedShutterModes & ImagePlatform.OnClick)
                    || !Settings.captureOnClick
                leftPadding: down.indicator ? down.indicator.width + 6 : 28
                rightPadding: up.indicator ? up.indicator.width + 6 : 28
                palette.text: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
                palette.buttonText: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
                palette.windowText: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
                down.indicator: Rectangle {
                    x: 2
                    y: 2
                    width: delaySpinBox.height - 4
                    height: delaySpinBox.height - 4
                    radius: 6
                    color: delaySpinBox.down.pressed ? Qt.rgba(1, 1, 1, 0.22)
                        : delaySpinBox.down.hovered ? Qt.rgba(1, 1, 1, 0.14)
                        : "transparent"
                    QQC.Label {
                        anchors.centerIn: parent
                        text: "−"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        color: delaySpinBox.enabled && delaySpinBox.value > delaySpinBox.from
                            ? (root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText)
                            : (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText)
                    }
                }
                up.indicator: Rectangle {
                    x: delaySpinBox.width - width - 2
                    y: 2
                    width: delaySpinBox.height - 4
                    height: delaySpinBox.height - 4
                    radius: 6
                    color: delaySpinBox.up.pressed ? Qt.rgba(1, 1, 1, 0.22)
                        : delaySpinBox.up.hovered ? Qt.rgba(1, 1, 1, 0.14)
                        : "transparent"
                    QQC.Label {
                        anchors.centerIn: parent
                        text: "+"
                        font.pixelSize: 14
                        font.weight: Font.Medium
                        color: delaySpinBox.enabled && delaySpinBox.value < delaySpinBox.to
                            ? (root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText)
                            : (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText)
                    }
                }
                background: Rectangle {
                    radius: 8
                    color: root.visionHud ? Qt.rgba(1, 1, 1, 0.12) : Kos.AppTheme.fieldSurface
                    border.width: 1
                    border.color: delaySpinBox.activeFocus ? Kos.AppTheme.accent
                        : (root.visionHud ? Qt.rgba(1, 1, 1, 0.22) : Kos.AppTheme.border)
                }
            }
        }
    }

    MenuDivider {}

    SectionHeader {
        text: i18nc("@title:menu", "Recording Settings")
    }

    ToggleMenuItem {
        text: i18nc("@option:check for recordings", "Include mouse pointer")
        checked: Settings.videoIncludePointer
        onTriggered: Settings.videoIncludePointer = checked
    }

    ToggleMenuItem {
        text: i18nc("@option:check for recordings", "Record system audio")
        checked: Settings.videoRecordSystemAudio
        onTriggered: Settings.videoRecordSystemAudio = checked
    }

    ToggleMenuItem {
        text: i18nc("@option:check for recordings", "Record microphone")
        checked: Settings.videoRecordMicrophone
        onTriggered: Settings.videoRecordMicrophone = checked
    }

    MenuDivider {}

    GlassMenuItem {
        text: i18nc("@action", "Configure NkShot…")
        symbol: "configure"
        onTriggered: contextWindow.showPreferencesDialog()
    }
}

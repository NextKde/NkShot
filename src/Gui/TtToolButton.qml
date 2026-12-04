/* SPDX-FileCopyrightText: 2025 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private

QQC.ToolButton {
    id: root
    // Glyph from the pinned Kos.Icons font, named the way Spectacle names it
    // upstream (freedesktop icon name). Falls back to icon.name so buttons that
    // take their icon from an Action keep working: SymbolMap translates either
    // form.
    property string symbol: ""
    property bool hasMenu: false
    property bool showDefaultToolTip: true
    property string toolTipText: ""
    readonly property bool visionHud: {
        for (let p = root.parent; p; p = p.parent) {
            if (p.visionSourceItem !== undefined) {
                return p.visionSourceItem !== null
            }
        }
        return false
    }
    readonly property int effectiveIconSize: root.visionHud ? 21 : QmlUtils.toolbarIconSize
    readonly property int effectiveButtonHeight: root.visionHud ? 34 : QmlUtils.toolbarButtonHeight
    readonly property color fgColor: !root.enabled
        ? (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kirigami.Theme.disabledTextColor)
        : (root.visionHud ? (root.checked ? "#1C1E24" : "#F5F7FA") : Kirigami.Theme.textColor)
    icon.color: root.fgColor
    icon.width: root.effectiveIconSize
    icon.height: root.effectiveIconSize
    implicitHeight: root.effectiveButtonHeight
    implicitWidth: display === QQC.ToolButton.IconOnly
        ? (root.hasMenu ? implicitHeight + 14 : implicitHeight)
        : implicitContentWidth + leftPadding + rightPadding
    topPadding: (height - Math.max(root.effectiveIconSize, implicitContentHeight)) / 2
    bottomPadding: topPadding
    leftPadding: display === QQC.ToolButton.IconOnly
        ? (root.hasMenu ? Math.max(6, (width - implicitContentWidth) / 2) : (height - root.effectiveIconSize) / 2)
        : (root.visionHud ? 11 : 8)
    rightPadding: leftPadding
    Binding {
        target: root
        property: "font.pixelSize"
        value: 15
        when: root.visionHud
    }
    width: display === QQC.ToolButton.IconOnly
        ? (root.hasMenu ? height + 14 : height)
        : implicitWidth
    // Keep actions, accessibility and keyboard focus native. Only the
    // surrounding capsule is custom drawn.
    background: Rectangle {
        radius: height / 2
        color: root.checked && root.visionHud ? Qt.rgba(1, 1, 1, 0.92)
            : root.down ? Qt.alpha(root.visionHud ? "#FFFFFF" : Kirigami.Theme.textColor, root.visionHud ? 0.24 : 0.15)
            : root.checked ? Qt.alpha(Kirigami.Theme.textColor, 0.14)
            : root.hovered ? Qt.alpha(root.visionHud ? "#FFFFFF" : Kirigami.Theme.textColor, root.visionHud ? 0.13 : 0.08)
            : "transparent"
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: parent.radius + 2
            color: "transparent"
            border.width: 2
            border.color: Kos.AppTheme.focusRing
            visible: root.visualFocus
        }
        Behavior on color {
            ColorAnimation { duration: Settings.reduceUiMotion ? 0 : Kirigami.Units.shortDuration }
        }
    }
    contentItem: SymbolLabel {
        symbol: root.symbol
            || (root.action && root.action.symbol !== undefined ? root.action.symbol : "")
            || root.icon.name
        text: root.text
        display: root.display
        spacing: Kirigami.Units.smallSpacing
        color: root.fgColor
        iconSize: root.effectiveIconSize
        hasMenu: root.hasMenu
        mirrored: root.mirrored
        font: root.font
    }
    Kos.KosToolTip {
        target: root
        text: root.toolTipText.length > 0 ? root.toolTipText : root.text
        when: root.showDefaultToolTip && root.display === QQC.ToolButton.IconOnly
        hovered: root.hovered
        showOnFocus: false
        darkAppearance: root.visionHud ? true : Kos.AppTheme.dark
        reduceTransparency: !Settings.useLiquidMaterial
        delay: 350
        font.pixelSize: 12
        cornerRadius: 10
    }
}

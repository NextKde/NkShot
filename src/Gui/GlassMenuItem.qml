/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami

SymbolMenuItem {
    id: root
    readonly property bool visionHud: (menu && menu.visionHud === true)
    readonly property color fgColor: visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
    readonly property color disabledFgColor: visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText
    implicitHeight: 30
    leftPadding: 8
    rightPadding: 8
    font.pixelSize: 13
    font.weight: Font.Normal
    Kirigami.Theme.inherit: false
    Kirigami.Theme.textColor: fgColor
    Kirigami.Theme.highlightedTextColor: visionHud ? "#FFFFFF" : Kos.AppTheme.paletteText
    Kirigami.Theme.disabledTextColor: disabledFgColor
    // Checked rows use the neutral selection fill, like LiquidPopoverItem.
    indicator: null
    icon.color: enabled ? fgColor : disabledFgColor
    palette.windowText: enabled ? fgColor : disabledFgColor
    palette.text: enabled ? fgColor : disabledFgColor
    background: Rectangle {
        radius: 8
        color: root.down ? Qt.alpha(root.fgColor, root.visionHud ? 0.22 : 0.13)
            : (root.checked && !root.visionHud) ? Qt.alpha(root.fgColor, 0.13)
            : root.highlighted || root.hovered ? Qt.alpha(root.fgColor, root.visionHud ? 0.13 : 0.07)
            : "transparent"
    }
}

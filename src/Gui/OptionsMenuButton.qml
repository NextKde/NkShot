/* SPDX-FileCopyrightText: 2025 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import org.kde.spectacle.private

TtToolButton {
    OptionsGlassMenu {
        id: optionsMenu
    }
    property alias menu: optionsMenu
    symbol: "configure"
    hasMenu: true
    text: i18nc("@action", "Options")
    down: pressed || menu.visible
    Accessible.role: Accessible.ButtonMenu
    onPressed: menu.popup(this)
}

/* SPDX-FileCopyrightText: 2025 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC
import org.kde.spectacle.private

TtToolButton {
    SceenshotModeMenu {
        id: screenshotMenu
    }
    property alias menu: screenshotMenu
    symbol: "camera-photo"
    hasMenu: true
    text: i18nc("@action select new screenshot mode", "New Screenshot")
    down: pressed || menu.visible
    Accessible.role: Accessible.ButtonMenu
    onPressed: menu.popup(this)
}

/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private

Kos.LiquidMenu {
    id: root
    reduceTransparency: !Settings.useLiquidMaterial
    Kirigami.Theme.inherit: !visionHud
    Kirigami.Theme.textColor: visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
    Kirigami.Theme.disabledTextColor: visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText
    delegate: GlassMenuItem {}
}

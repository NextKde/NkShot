/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC
import Kos.Ui as Kos

QQC.MenuSeparator {
    id: root
    property bool visionHud: (parent && parent.visionHud === true)
        || (ListView.view && ListView.view.parent && ListView.view.parent.visionHud === true)
    padding: 6
    topPadding: 5
    bottomPadding: 5
    contentItem: Rectangle {
        implicitHeight: 1
        color: root.visionHud ? Qt.rgba(1, 1, 1, 0.16) : Kos.AppTheme.border
    }
}

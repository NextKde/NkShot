/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private

QQC.Menu {
    id: root
    property var _backdrop: null
    property Item visionSourceItem: null
    property bool visionHud: {
        for (let p = root.parent; p; p = p.parent) {
            if (p.visionHud === true) {
                return true
            }
            if (p.visionSourceItem !== undefined) {
                return p.visionSourceItem !== null
            }
        }
        return false
    }

    function refreshBackdrop() {
        const win = root.parent ? root.parent.Window.window : root.Window.window
        _backdrop = Kos.LiquidStyle.backdropForItem(root.parent, win)
    }

    Component.onCompleted: Qt.callLater(refreshBackdrop)
    onParentChanged: Qt.callLater(refreshBackdrop)
    onAboutToShow: refreshBackdrop()
    onOpened: refreshBackdrop()
    width: 240
    padding: 6
    popupType: QQC.Popup.Item
    Kirigami.Theme.inherit: !visionHud
    Kirigami.Theme.textColor: visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
    Kirigami.Theme.disabledTextColor: visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText
    palette.windowText: visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
    palette.text: visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
    palette.buttonText: visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
    palette.base: Kos.AppTheme.contentBackground
    palette.button: Kos.AppTheme.controlBackground
    delegate: GlassMenuItem {}
    // Rows own their neutral hover/selection fill; the style's list highlight is blue.
    Binding {
        target: root.contentItem
        property: "highlight"
        value: null
    }
    background: Item {
        VisionGlass {
            anchors.fill: parent
            visible: root.visionHud
            sourceItem: root.visionSourceItem ? root.visionSourceItem : (root._backdrop ? root._backdrop.sourceItem : null)
            radius: 14
            reduceTransparency: !Settings.useLiquidMaterial
        }
        Kos.LiquidPanelSurface {
            anchors.fill: parent
            visible: !root.visionHud
            cornerRadius: 14
            backdrop: root._backdrop
            reduceTransparency: !Settings.useLiquidMaterial
            tintColor: Kos.AppTheme.contentBackground
        }
    }
}

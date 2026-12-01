/* SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Templates as T
import QtQuick.Window
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private

T.Pane {
    id: root
    // Stable semantic API for joined toolbars, independent of background type.
    readonly property real backgroundBorderWidth: contextWindow.dprRound(1)
    readonly property color solidBackgroundColor: visionSourceItem !== null
        ? Qt.rgba(30 / 255, 32 / 255, 38 / 255, 0.92)
        : Kos.AppTheme.contentSecondaryBackground
    palette.window: solidBackgroundColor
    palette.windowText: visionSourceItem !== null ? "#F5F7FA" : Kos.AppTheme.paletteText
    palette.text: visionSourceItem !== null ? "#F5F7FA" : Kos.AppTheme.paletteText
    palette.buttonText: visionSourceItem !== null ? "#F5F7FA" : Kos.AppTheme.paletteText
    Kirigami.Theme.inherit: visionSourceItem === null
    Kirigami.Theme.textColor: visionSourceItem !== null ? "#F5F7FA" : Kos.AppTheme.paletteText
    Kirigami.Theme.disabledTextColor: visionSourceItem !== null ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText
    palette.button: Kos.AppTheme.controlBackground
    palette.base: Kos.AppTheme.contentBackground
    palette.light: Kos.AppTheme.border
    palette.mid: Kos.AppTheme.border
    // Same canonical material used by NextKde apps, with no compositor blur request.
    // Match LiquidPanelSurface's default, including joined-panel fallback corners.
    property real radius: 14
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property real backgroundColorOpacity: Kos.LiquidStyle.panelMaterialOpacity
    property Kos.LiquidBackdrop backdrop: Kos.LiquidStyle.backdropFor(root.Window.window)
    property Item visionSourceItem: null
    readonly property bool uniformCorners: topLeftRadius === radius && topRightRadius === radius
        && bottomLeftRadius === radius && bottomRightRadius === radius

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            contentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             contentHeight + topPadding + bottomPadding)

    padding: visionSourceItem !== null ? 4 : 6
    spacing: visionSourceItem !== null ? 3 : 4

    background: Item {
        Kos.VisionGlass {
            anchors.fill: parent
            visible: root.uniformCorners && root.visionSourceItem !== null && GraphicsInfo.api !== GraphicsInfo.Software && Settings.useLiquidMaterial
            sourceItem: root.visionSourceItem
            radius: root.radius
            reduceTransparency: !Settings.useLiquidMaterial
        }
        Kos.LiquidPanelSurface {
            anchors.fill: parent
            visible: root.uniformCorners && root.visionSourceItem === null && GraphicsInfo.api !== GraphicsInfo.Software && Settings.useLiquidMaterial
            backdrop: root.backdrop
            cornerRadius: root.radius
            materialOpacity: root.backgroundColorOpacity
            tintColor: root.palette.window
            darkAppearance: Kos.AppTheme.relativeLuminance(root.palette.window) < 0.28
            reduceTransparency: !Settings.useLiquidMaterial
        }
        // Joined annotation-option panels need independent corner radii, which
        // the shared material does not expose. Keep a truthful opaque fallback.
        FloatingBackground {
            anchors.fill: parent
            visible: !root.uniformCorners || GraphicsInfo.api === GraphicsInfo.Software || !Settings.useLiquidMaterial
            color: root.palette.window
            radius: root.radius
            corners.topLeftRadius: root.topLeftRadius
            corners.topRightRadius: root.topRightRadius
            corners.bottomLeftRadius: root.bottomLeftRadius
            corners.bottomRightRadius: root.bottomRightRadius
            border.width: 0
            shadow.color: Qt.rgba(0, 0, 0, 0.16)
        }
    }
}

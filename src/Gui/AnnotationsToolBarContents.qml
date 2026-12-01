/* SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Templates as T
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.spectacle.private
import org.kde.kquickimageeditor

ButtonGrid {
    id: root
    objectName: "nkshotToolPalette"
    required property AnnotationDocument editorDocument
    property bool paletteMode: false
    property bool essentialsOnly: false
    property bool annotationOnly: false
    property bool showUndoRedo: true
    property bool showNoneButton: false
    property alias checkedButton: toolGroup.checkedButton
    readonly property bool extraMenuVisible: extraToolsMenu.visible
    property bool isFullscreenCapture: false

    function rounded(value) {
        const dpr = Screen.devicePixelRatio || 1
        return Math.round(value * dpr) / dpr
    }

    readonly property AnnotationTool tool: root.editorDocument.tool
    readonly property int toolType: tool?.type ?? AnnotationTool.NoTool

    Loader {
        visible: active
        active: root.showUndoRedo
        sourceComponent: UndoRedoGroup {
            editorDocument: root.editorDocument
            animationsEnabled: root.animationsEnabled
            buttonHeight: QmlUtils.toolbarButtonHeight
            height: flow === Grid.LeftToRight ? buttonHeight : implicitHeight
            width: flow === Grid.TopToBottom ? buttonHeight : implicitWidth
            buttonFocusPolicy: root.buttonFocusPolicy
            flow: root.flow
            spacing: root.spacing
        }
    }

    QQC.ButtonGroup {
        id: toolGroup
        exclusive: true
    }

    QQC.ToolTip {
        id: tooltip
        property T.AbstractButton target: null
        readonly property Item visionSourceItem: {
            for (let p = root.parent; p; p = p.parent) {
                if (p.visionSourceItem !== undefined) {
                    return p.visionSourceItem
                }
            }
            return null
        }
        readonly property bool visionHud: visionSourceItem !== null
        function shouldShow(target: T.AbstractButton) : bool {
            return target && (target.hovered || target.pressed)
                && target.display === QQC.ToolButton.IconOnly
        }
        parent: target || root
        delay: 350
        padding: 6
        leftPadding: 10
        rightPadding: 10
        font.pixelSize: 12
        text: {
            let name = target?.text ?? ""
            if (root.essentialsOnly && target?.toolKey) name += " (" + target.toolKey + ")"
            let extraHelp = target?.extraHelp ?? ""
            if (!extraHelp) {
                return name
            }
            extraHelp = extraHelp.replace(/\n/g, "<br>")
            // NOTE: We can't use CSS here because it's pretty broken in Qt Quick.
            // You either get the CSS as plain text in your output or rich text
            // formatting is just completely stopped.
            return `<html>${name}<br><font size="-1">${extraHelp}</font></html>`
        }
        visible: shouldShow(target)
        contentItem: Text {
            text: tooltip.text
            font: tooltip.font
            color: tooltip.visionHud || Kos.AppTheme.dark ? "#F5F7FA" : Kos.AppTheme.paletteText
            wrapMode: Text.Wrap
        }
        background: Item {
            Kos.LiquidOuterShadow {
                anchors.fill: parent
                visible: !tooltip.visionHud && Settings.useLiquidMaterial
                radius: 10
                shadowOpacity: Kos.AppTheme.dark ? 0.24 : 0.12
                softness: 4
                spread: 12
                offset: Qt.vector2d(0, 1)
            }
            Kos.VisionGlass {
                anchors.fill: parent
                visible: tooltip.visionHud
                sourceItem: tooltip.visionSourceItem
                radius: 10
                reduceTransparency: !Settings.useLiquidMaterial
            }
            Rectangle {
                anchors.fill: parent
                visible: !tooltip.visionHud
                radius: 10
                color: Kos.AppTheme.dark ? "#303034" : "#F0F0F1"
                border.width: 1
                border.color: Kos.AppTheme.border
            }
        }
        Binding on x {
            value: root.mirrored ?
                -root.parent.leftPadding - tooltip.width
                : (tooltip.target ? tooltip.target.width + root.parent.rightPadding : 0)
            when: root.flow === Grid.TopToBottom && tooltip.target
            restoreMode: Binding.RestoreBindingOrValue
        }
        Binding on y {
            value: tooltip.target ? // target check needed to prevent warnings
                root.rounded((tooltip.target.height - tooltip.height) / 2) : 0
            when: root.flow === Grid.TopToBottom && tooltip.target
            restoreMode: Binding.RestoreBindingOrValue
        }
    }

    component ToolButton: TtToolButton {
        id: button
        showDefaultToolTip: false
        property string extraHelp: ""
        property bool secondary: false
        property bool needsBaseImage: false
        property string toolKey: ""
        Shortcut {
            sequence: button.toolKey
            enabled: root.essentialsOnly && button.visible && button.enabled && button.toolKey.length > 0
            context: Qt.WindowShortcut
            onActivated: button.clicked()
        }
        visible: (!root.essentialsOnly || !secondary) && (!root.annotationOnly || !needsBaseImage)
        implicitWidth: root.paletteMode ? QmlUtils.toolbarButtonHeight
            : implicitContentWidth + leftPadding + rightPadding
        focusPolicy: root.buttonFocusPolicy
        display: root.displayMode
        checkable: true
        containmentMask: Item {
            parent: button
            // A palette lives inside layouts; its position is not an outer hit margin.
            readonly property rect rect: root.paletteMode
                ? Qt.rect(-root.spacing / 2, -root.spacing / 2,
                    parent.width + root.spacing, parent.height + root.spacing)
                : root.flow === Grid.TopToBottom
                    ? Qt.rect(-root.x, -root.spacing / 2, parent.width + root.x * 2, parent.height + root.spacing)
                    : Qt.rect(-root.spacing / 2, -root.y, parent.width + root.spacing, parent.height + root.y * 2)
            x: rect.x
            y: rect.y
            width: rect.width
            height: rect.height
        }
        Binding {
            target: tooltip
            property: "target"
            value: button
            when: tooltip.shouldShow(button)
            restoreMode: Binding.RestoreNone
        }
    }

    // Used in the image viewer where one might want to drag and drop or pan around a viewport
    Loader {
        active: root.showNoneButton && !root.essentialsOnly
        visible: active
        sourceComponent: ToolButton {
            QQC.ButtonGroup.group: toolGroup
            text: i18nc("@action:intoolbar no tool, to allow dragging", "Pan")
            symbol: "transform-browse"
            onClicked: root.tool.type = AnnotationTool.NoTool
            // Setting checked in onCompleted so clicking the crop tool doesn't check this instead.
            Component.onCompleted: {
                checked = root.toolType === AnnotationTool.NoTool
            }
        }
    }
    ToolButton {
        id: cropToolButton
        toolKey: "Alt+1"
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar crop image tool", "Crop")
        needsBaseImage: true
        symbol: "transform-crop"
        checked: root.toolType === (root.isFullscreenCapture ? AnnotationTool.NoTool : AnnotationTool.CropTool)
        onClicked: root.tool.type = (root.isFullscreenCapture ? AnnotationTool.NoTool : AnnotationTool.CropTool)
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar select annotation tool", "Select")
        toolKey: "Alt+2"
        symbol: "edit-select"
        enabled: root.editorDocument.undoStackDepth > 0
        checked: root.toolType === AnnotationTool.SelectTool
        onClicked: root.tool.type = AnnotationTool.SelectTool
    }
    ToolButton {
        objectName: "nkshotFreehandTool"
        id: freehandButton
        toolKey: "Alt+3"
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar freehand line tool", "Freehand")
        extraHelp: i18nc("@info:tooltip", "Shift: Snap to straight lines")
        symbol: "draw-freehand"
        checked: root.toolType === AnnotationTool.FreehandTool
        onClicked: root.tool.type = AnnotationTool.FreehandTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar highlighter line tool", "Highlighter")
        extraHelp: freehandButton.extraHelp
        secondary: true
        symbol: "draw-highlight"
        checked: root.toolType === AnnotationTool.HighlighterTool
        onClicked: root.tool.type = AnnotationTool.HighlighterTool
    }
    ToolButton {
        id: lineButton
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar straight line tool", "Line")
        extraHelp: i18nc("@info:tooltip", "Shift: Snap to 45 degree increments")
        secondary: true
        symbol: "draw-line"
        checked: root.toolType === AnnotationTool.LineTool
        onClicked: root.tool.type = AnnotationTool.LineTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar arrow line tool", "Arrow")
        toolKey: "Alt+4"
        extraHelp: lineButton.extraHelp
        symbol: "draw-arrow"
        checked: root.toolType === AnnotationTool.ArrowTool
        onClicked: root.tool.type = AnnotationTool.ArrowTool
    }
    ToolButton {
        id: rectangleButton
        toolKey: "Alt+5"
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar rectangle tool", "Rectangle")
        extraHelp: i18nc("@info:tooltip",
            "Shift: Snap to diagonal movements\nControl: Resize from center")
        symbol: "draw-rectangle"
        checked: root.toolType === AnnotationTool.RectangleTool
        onClicked: root.tool.type = AnnotationTool.RectangleTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar ellipse tool", "Ellipse")
        extraHelp: rectangleButton.extraHelp
        secondary: true
        symbol: "draw-ellipse"
        checked: root.toolType === AnnotationTool.EllipseTool
        onClicked: root.tool.type = AnnotationTool.EllipseTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar pixelate tool", "Pixelate")
        needsBaseImage: true
        toolKey: "Alt+6"
        extraHelp: rectangleButton.extraHelp
        symbol: "pixelate"
        checked: root.toolType === AnnotationTool.PixelateTool
        onClicked: root.tool.type = AnnotationTool.PixelateTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar blur tool", "Blur")
        needsBaseImage: true
        extraHelp: rectangleButton.extraHelp
        secondary: true
        symbol: "blur"
        checked: root.toolType === AnnotationTool.BlurTool
        onClicked: root.tool.type = AnnotationTool.BlurTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar text tool", "Text")
        toolKey: "Alt+7"
        symbol: "draw-text"
        checked: root.toolType === AnnotationTool.TextTool
        onClicked: root.tool.type = AnnotationTool.TextTool
    }
    ToolButton {
        QQC.ButtonGroup.group: toolGroup
        text: i18nc("@action:intoolbar number stamp tool", "Number")
        secondary: true
        symbol: "draw-number"
        checked: root.toolType === AnnotationTool.NumberTool
        onClicked: root.tool.type = AnnotationTool.NumberTool
    }
    component ExtraMenuItem: GlassMenuItem {}
    TtToolButton {
        id: extraToolsButton
        objectName: "nkshotMoreToolsButton"
        Accessible.role: Accessible.ButtonMenu
        visible: root.essentialsOnly
        display: QQC.AbstractButton.IconOnly
        readonly property var secondaryTools: [AnnotationTool.HighlighterTool, AnnotationTool.LineTool, AnnotationTool.EllipseTool]
            .concat(root.annotationOnly ? [] : [AnnotationTool.BlurTool]).concat([AnnotationTool.NumberTool])
            .concat(root.showNoneButton ? [AnnotationTool.NoTool] : [])
        readonly property var secondaryIcons: ["draw-highlight", "draw-line", "draw-ellipse"]
            .concat(root.annotationOnly ? [] : ["blur"]).concat(["draw-number"])
            .concat(root.showNoneButton ? ["transform-browse"] : [])
        readonly property var secondaryNames: [i18nc("@action", "Highlighter"), i18nc("@action", "Line"), i18nc("@action", "Ellipse")]
            .concat(root.annotationOnly ? [] : [i18nc("@action", "Blur")]).concat([i18nc("@action", "Number")])
            .concat(root.showNoneButton ? [i18nc("@action", "Pan")] : [])
        readonly property int selectedIndex: secondaryTools.indexOf(root.toolType)
        checked: selectedIndex >= 0
        text: selectedIndex >= 0 ? secondaryNames[selectedIndex] : i18nc("@action", "More tools")
        symbol: selectedIndex >= 0 ? secondaryIcons[selectedIndex] : "view-more-symbolic"
        onClicked: extraToolsMenu.popup()
        GlassMenu {
            id: extraToolsMenu
            width: 220
            objectName: "nkshotExtraToolsMenu"
            y: -height - 8
            ExtraMenuItem {
                objectName: "nkshotExtraPan"
                visible: root.showNoneButton
                height: visible ? implicitHeight : 0
                text: i18nc("@action", "Pan image")
                icon.name: "transform-browse"
                checkable: true
                checked: root.toolType === AnnotationTool.NoTool
                onTriggered: root.tool.type = AnnotationTool.NoTool
            }
            QQC.MenuSeparator {
                visible: root.showNoneButton
                height: visible ? implicitHeight : 0
                contentItem: Rectangle {
                    implicitHeight: 1
                    color: extraToolsMenu.visionHud ? Qt.rgba(1, 1, 1, 0.16) : Kos.AppTheme.border
                }
            }
            ExtraMenuItem {
                objectName: "nkshotExtraHighlighter"
                text: i18nc("@action", "Highlighter")
                icon.name: "draw-highlight"
                checkable: true
                checked: root.toolType === AnnotationTool.HighlighterTool
                onTriggered: root.tool.type = AnnotationTool.HighlighterTool
            }
            ExtraMenuItem {
                objectName: "nkshotExtraLine"
                text: i18nc("@action", "Line")
                icon.name: "draw-line"
                checkable: true
                checked: root.toolType === AnnotationTool.LineTool
                onTriggered: root.tool.type = AnnotationTool.LineTool
            }
            ExtraMenuItem {
                objectName: "nkshotExtraEllipse"
                text: i18nc("@action", "Ellipse")
                icon.name: "draw-ellipse"
                checkable: true
                checked: root.toolType === AnnotationTool.EllipseTool
                onTriggered: root.tool.type = AnnotationTool.EllipseTool
            }
            ExtraMenuItem {
                objectName: "nkshotSolidCoverPreset"
                visible: !root.annotationOnly
                height: visible ? implicitHeight : 0
                text: i18nc("@action", "Solid cover preset")
                icon.name: "security-high"
                onTriggered: {
                    // A preset for the existing rectangle tool, not a destructive
                    // erase. Deselect first so configuring it cannot alter a mark.
                    root.editorDocument.deselectItem()
                    root.tool.type = AnnotationTool.RectangleTool
                    root.tool.strokeWidth = 0
                    root.tool.strokeColor = "#000000"
                    root.tool.fillColor = "#000000"
                    root.tool.shadow = false
                    InlineMessageModel.push(InlineMessageModel.InformationalType,
                        i18nc("@info", "Draw beyond the sensitive content, then export a copy to share. The editable original still retains undo history."))
                }
            }
            ExtraMenuItem {
                objectName: "nkshotExtraBlur"
                visible: !root.annotationOnly
                height: visible ? implicitHeight : 0
                text: i18nc("@action", "Blur")
                icon.name: "blur"
                checkable: true
                checked: root.toolType === AnnotationTool.BlurTool
                onTriggered: root.tool.type = AnnotationTool.BlurTool
            }
            ExtraMenuItem {
                objectName: "nkshotExtraNumber"
                text: i18nc("@action", "Number")
                icon.name: "draw-number"
                checkable: true
                checked: root.toolType === AnnotationTool.NumberTool
                onTriggered: root.tool.type = AnnotationTool.NumberTool
            }
        }
    }

}

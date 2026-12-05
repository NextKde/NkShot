/* SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import Kos.Ui as Kos
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private
import org.kde.kquickimageeditor

Grid {
    id: root
    objectName: "nkshotToolProperties"
    function rounded(value) { const dpr = Screen.devicePixelRatio || 1; return Math.round(value * dpr) / dpr }
    required property AnnotationDocument editorDocument
    property bool verticalLayout: false
    columns: verticalLayout ? 1 : -1
    rows: verticalLayout ? -1 : 1
    verticalItemAlignment: Grid.AlignVCenter

    readonly property AnnotationDocument document: root.editorDocument
    readonly property AnnotationTool tool: document.tool
    readonly property SelectedItemWrapper selectedItem: document.selectedItem

    readonly property bool useSelectionOptions: tool.type === AnnotationTool.SelectTool || (tool.type === AnnotationTool.TextTool && selectedItem.options & AnnotationTool.TextOption)
    readonly property int options: useSelectionOptions ? selectedItem.options : tool.options
    property int displayMode: QQC.AbstractButton.TextBesideIcon
    property int buttonFocusPolicy: Qt.StrongFocus
    readonly property bool mirrored: effectiveLayoutDirection === Qt.RightToLeft
    readonly property Item visionSourceItem: {
        for (let p = root.parent; p; p = p.parent) {
            if (p.visionSourceItem !== undefined) {
                return p.visionSourceItem
            }
        }
        return null
    }
    readonly property bool visionHud: visionSourceItem !== null
    readonly property bool hasOpenPopover: colorPopover.visible || fontPopover.visible

    function currentColorForOption(option) {
        if (option === AnnotationTool.StrokeOption) {
            return root.useSelectionOptions ? root.selectedItem.strokeColor : root.tool.strokeColor
        }
        if (option === AnnotationTool.FillOption) {
            return root.useSelectionOptions ? root.selectedItem.fillColor : root.tool.fillColor
        }
        if (option === AnnotationTool.FontOption) {
            return root.useSelectionOptions ? root.selectedItem.fontColor : root.tool.fontColor
        }
        return "#FF3B30"
    }

    function applyColorForOption(option, newColor) {
        const updateSelected = (setterTool, setterSelected) => {
            if (root.tool.type === AnnotationTool.SelectTool) {
                setterSelected(newColor)
                commitChangesTimer.restart()
            } else if (root.tool.type === AnnotationTool.TextTool
                && (root.selectedItem.options & AnnotationTool.TextOption)) {
                setterTool(newColor)
                setterSelected(newColor)
                commitChangesTimer.restart()
            } else {
                setterTool(newColor)
            }
        }
        if (option === AnnotationTool.StrokeOption) {
            updateSelected(c => { root.tool.strokeColor = c }, c => { root.selectedItem.strokeColor = c })
        } else if (option === AnnotationTool.FillOption) {
            updateSelected(c => { root.tool.fillColor = c }, c => { root.selectedItem.fillColor = c })
        } else if (option === AnnotationTool.FontOption) {
            updateSelected(c => { root.tool.fontColor = c }, c => { root.selectedItem.fontColor = c })
        }
    }

    function positionPopover(popover, anchor) {
        const win = Window.window
        const pos = anchor.mapToItem(root, 0, 0)
        let targetX = Math.round(pos.x + anchor.width / 2 - popover.width / 2)
        if (win) {
            const winLeft = root.mapFromItem(null, 8, 0).x
            const winRight = root.mapFromItem(null, win.width - popover.width - 8, 0).x
            targetX = Math.max(winLeft, Math.min(targetX, winRight))
        }
        const inBottomHalf = win ? root.mapToItem(null, 0, pos.y + anchor.height / 2).y > win.height * 0.5 : false
        popover.x = targetX
        popover.y = Math.round(inBottomHalf ? (pos.y - popover.height - 6) : (pos.y + anchor.height + 6))
    }

    function openColorPopover(option, anchor) {
        if (fontPopover.visible) {
            fontPopover.close()
        }
        colorPopover.activeOption = option
        colorPopover.selectedColor = currentColorForOption(option)
        positionPopover(colorPopover, anchor)
        colorPopover.open()
    }

    function applySelectedFont(newFont) {
        if (root.tool.type === AnnotationTool.SelectTool) {
            root.selectedItem.font = newFont
            commitChangesTimer.restart()
        } else if (root.tool.type === AnnotationTool.TextTool
            && (root.selectedItem.options & AnnotationTool.TextOption)) {
            root.tool.font = newFont
            root.selectedItem.font = newFont
            commitChangesTimer.restart()
        } else {
            root.tool.font = newFont
        }
    }

    function openFontPopover(anchor) {
        if (colorPopover.visible) {
            colorPopover.close()
        }
        fontPopover.selectedFont = root.useSelectionOptions ? root.selectedItem.font : root.tool.font
        positionPopover(fontPopover, anchor)
        fontPopover.open()
    }

    clip: childrenRect.width > width || childrenRect.height > height
    spacing: Kirigami.Units.mediumSpacing

    function flushPendingChanges() {
        if (commitChangesTimer.running) {
            commitChangesTimer.stop()
            root.selectedItem.commitChanges()
        }
    }

    Timer {
        id: commitChangesTimer
        interval: 250
        onTriggered: root.selectedItem.commitChanges()
    }

    Connections {
        target: root.document
        function onSelectedItemWrapperChanged() {
            commitChangesTimer.stop()
        }
    }

    component ToolButton: TtToolButton {
        focusPolicy: root.buttonFocusPolicy
        display: root.displayMode
    }

    component PropertyCheckBox: Kos.KosCheckBox {
        id: propertyCheckBox
        implicitHeight: root.visionHud ? 34 : QmlUtils.toolbarButtonHeight
        implicitWidth: root.verticalLayout ? Math.max(96, implicitContentWidth + leftPadding + rightPadding) : implicitContentWidth + leftPadding + rightPadding
        Binding {
            target: propertyCheckBox
            property: "font.pixelSize"
            value: 15
            when: root.visionHud
        }
        indicator: Rectangle {
            implicitWidth: 20
            implicitHeight: 20
            x: propertyCheckBox.leftPadding
            y: (propertyCheckBox.height - height) / 2
            radius: 6
            color: propertyCheckBox.checked ? Kos.AppTheme.accent
                : (root.visionHud ? Qt.rgba(1, 1, 1, 0.14) : Kos.AppTheme.fieldSurface)
            border.width: propertyCheckBox.activeFocus ? 2 : 1
            border.color: propertyCheckBox.checked || propertyCheckBox.activeFocus ? Kos.AppTheme.accent
                : (root.visionHud ? Qt.rgba(1, 1, 1, 0.28) : Kos.AppTheme.borderHover)
            Text {
                anchors.centerIn: parent
                text: propertyCheckBox.checkState === Qt.PartiallyChecked ? "−" : "✓"
                visible: propertyCheckBox.checkState !== Qt.Unchecked
                color: Kos.AppTheme.accentText
                font.pixelSize: 14
            }
        }
        contentItem: QQC.Label {
            text: propertyCheckBox.text
            font: propertyCheckBox.font
            leftPadding: propertyCheckBox.indicator.width + propertyCheckBox.spacing
            verticalAlignment: Text.AlignVCenter
            color: propertyCheckBox.enabled
                ? (root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText)
                : (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText)
            elide: Text.ElideRight
        }
    }

    component PropertySpinBox: Kos.LiquidSpinBox {
        id: propertySpinBox
        implicitHeight: root.visionHud ? 34 : QmlUtils.toolbarButtonHeight
        visionHud: root.visionHud
        Binding {
            target: propertySpinBox
            property: "font.pixelSize"
            value: 15
            when: root.visionHud
        }
    }

    component OptionLabel: QQC.Label {
        id: optionLabel
        color: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
        Binding {
            target: optionLabel
            property: "font.pixelSize"
            value: 15
            when: root.visionHud
        }
    }

    component OptionSeparator: Rectangle {
        implicitWidth: root.verticalLayout ? Math.max(strokeLoader.width, fillLoader.width, strengthLoader.width, fontLoader.width, numberLoader.width) : 1
        implicitHeight: root.verticalLayout ? 1 : 16
        radius: 0.5
        color: root.visionHud ? Qt.rgba(1, 1, 1, 0.20) : Kos.AppTheme.border
    }

    Loader { // stroke
        id: strokeLoader
        visible: active
        active: root.options & AnnotationTool.StrokeOption
        sourceComponent: Row {
            spacing: root.spacing

            PropertyCheckBox {
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Stroke:")
                checked: colorRect.color.a > 0
                onToggled: if (root.useSelectionOptions) {
                    root.selectedItem.strokeColor.a = checked
                } else {
                    root.tool.strokeColor.a = checked
                }
            }

            PropertySpinBox {
                id: spinBox
                objectName: "nkshotStrokeWidth"
                function setStrokeWidth() {
                    if (root.useSelectionOptions && root.selectedItem.strokeWidth !== spinBox.value) {
                        root.selectedItem.strokeWidth = spinBox.value
                        commitChangesTimer.restart()
                    } else {
                        root.tool.strokeWidth = spinBox.value
                    }
                }
                anchors.verticalCenter: parent.verticalCenter
                from: fillLoader.active ? 0 : 1
                to: 99
                stepSize: 1
                value: root.useSelectionOptions ? root.selectedItem.strokeWidth : root.tool.strokeWidth
                textFromValue: (value, locale) => {
                    // we don't use the locale here because the px suffix
                    // needs to be treated as a translatable string, which
                    // doesn't take into account the locale passed in here.
                    // but it's going to be the application locale
                    // which ki18n uses so it doesn't matter that much
                    // unless someone decides to set the locale for a specific
                    // part of spectacle in the future.
                    return i18ncp("px: pixels", "%1px", "%1px", Math.round(value))
                }
                valueFromText: (text, locale) => {
                    return Number.fromLocaleString(locale, text.replace(/\D/g,''))
                }
                Kos.KosToolTip {
                    target: spinBox
                    text: i18n("Stroke Width")
                    hovered: spinBox.hovered
                    showOnFocus: false
                    darkAppearance: root.visionHud ? true : Kos.AppTheme.dark
                    reduceTransparency: !Settings.useLiquidMaterial
                    delay: 350
                    font.pixelSize: 12
                    cornerRadius: 10
                }
                // not using onValueModified because of https://bugreports.qt.io/browse/QTBUG-91281
                /* When we change the value of the control, we set the corresponding property in the
                 * annotation tool or selected annotation (if we have a selected annotation).
                 * If we have a selected annotation, we then restart a timer to commit the change as
                 * a new undoable item.
                 * We delay the call for doing the things above to prevent the property in the
                 * selected annotation from being set to the control's value before the control's
                 * value is set to the value from the selected annotation when changing selected
                 * annotations.
                 * If we don't do this, the property for a selected annotation can be unintentionally
                 * set to the value from the previous selected action.
                 * In the initial patch porting to Qt Quick, I originally used a Binding object with
                 * `delayed: true`, but that actually didn't prevent the issue. For some reason,
                 * using callLater in a signal handler did, so that's what I went with.
                 */
                onValueChanged: Qt.callLater(setStrokeWidth)
                Binding {
                    target: spinBox.contentItem
                    property: "horizontalAlignment"
                    value: Text.AlignRight
                    restoreMode: Binding.RestoreNone
                }
                TextContextMenuConnection {
                    target: spinBox.contentItem
                }
            }

            ToolButton {
                id: strokeColorBtn
                anchors.verticalCenter: parent.verticalCenter
                display: QQC.ToolButton.IconOnly
                toolTipText: i18n("Stroke Color")
                Rectangle { // should we use some kind of image provider instead?
                    id: colorRect
                    anchors.centerIn: parent
                    width: root.visionHud ? 22 : Kirigami.Units.gridUnit
                    height: width
                    radius: height / 2
                    color: root.useSelectionOptions ? root.selectedItem.strokeColor : root.tool.strokeColor
                    border.color: Qt.rgba(parent.palette.windowText.r,
                                          parent.palette.windowText.g,
                                          parent.palette.windowText.b, 0.5)
                    border.width: 1
                }
                onClicked: root.openColorPopover(AnnotationTool.StrokeOption, strokeColorBtn)
            }
        }
    }

    OptionSeparator {
        visible: strokeLoader.visible && (fillLoader.visible || strengthLoader.visible || fontLoader.visible || numberLoader.visible || shadowCheckBox.visible)
    }

    Loader { // fill
        id: fillLoader
        visible: active
        active: root.options & AnnotationTool.FillOption
        sourceComponent: Row {
            spacing: root.spacing

            PropertyCheckBox {
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Fill:")
                checked: colorRect.color.a > 0
                onToggled: if (root.useSelectionOptions) {
                    root.selectedItem.fillColor.a = checked
                } else {
                    root.tool.fillColor.a = checked
                }
            }

            ToolButton {
                id: fillColorBtn
                anchors.verticalCenter: parent.verticalCenter
                display: QQC.ToolButton.IconOnly
                toolTipText: i18n("Fill Color")
                Rectangle {
                    id: colorRect
                    anchors.centerIn: parent
                    width: root.visionHud ? 22 : Kirigami.Units.gridUnit
                    height: width
                    radius: height / 2
                    color: root.useSelectionOptions ? root.selectedItem.fillColor : root.tool.fillColor
                    border.color: Qt.rgba(parent.palette.windowText.r,
                                          parent.palette.windowText.g,
                                          parent.palette.windowText.b, 0.5)
                    border.width: 1
                }
                onClicked: root.openColorPopover(AnnotationTool.FillOption, fillColorBtn)
            }
        }
    }

    OptionSeparator {
        visible: fillLoader.visible && (strengthLoader.visible || fontLoader.visible || numberLoader.visible || shadowCheckBox.visible)
    }

    Loader { // strength
        id: strengthLoader
        visible: active
        active: root.options & AnnotationTool.StrengthOption
        sourceComponent: Row {
            spacing: root.spacing
            leftPadding: spacing
            rightPadding: spacing

            OptionLabel {
                width: root.rounded(implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: i18nc("@label:slider strength of effect", "Strength:")
            }

            PopupSlider {
                id: slider
                readonly property real strength: root.useSelectionOptions ? root.selectedItem.strength : root.tool.strength
                anchors.verticalCenter: parent.verticalCenter
                materialForm: false
                implicitWidth: 140
                implicitHeight: root.visionHud ? 34 : QmlUtils.toolbarButtonHeight
                value: strength
                wheelStep: 0.05
                appearanceMode: root.visionHud ? "dark" : (Kos.AppTheme.dark ? "dark" : "light")
                trackColor: root.visionHud ? Qt.rgba(1, 1, 1, 0.22) : Kos.AppTheme.controlBackground
                function setStrength(nextValue) {
                    if (root.useSelectionOptions && root.selectedItem.strength !== nextValue) {
                        root.selectedItem.strength = nextValue
                        commitChangesTimer.restart()
                    } else if (root.tool.strength !== nextValue) {
                        root.tool.strength = nextValue
                    }
                }
                onPreviewChanged: nextValue => setStrength(nextValue)
                onCommitRequested: nextValue => setStrength(nextValue)
                Kos.KosToolTip {
                    target: slider
                    text: i18nc("@info:tooltip", "The strength of the effect.")
                    hovered: slider._hovered
                    showOnFocus: false
                    darkAppearance: root.visionHud ? true : Kos.AppTheme.dark
                    reduceTransparency: !Settings.useLiquidMaterial
                    delay: 350
                    font.pixelSize: 12
                    cornerRadius: 10
                }
            }
        }
    }

    OptionSeparator {
        visible: strengthLoader.visible && (fontLoader.visible || numberLoader.visible || shadowCheckBox.visible)
    }

    Loader { // font
        id: fontLoader
        visible: active
        active: root.options & AnnotationTool.FontOption
        sourceComponent: Row {
            spacing: root.spacing

            OptionLabel {
                leftPadding: root.mirrored ? 0 : parent.spacing
                rightPadding: root.mirrored ? parent.spacing : 0
                width: root.rounded(implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Font:")
            }

            ToolButton {
                id: fontButton
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: root.rounded(implicitContentWidth)
                display: QQC.ToolButton.TextOnly
                contentItem: QQC.Label {
                    id: fontButtonLabel
                    readonly property font currentFont: root.useSelectionOptions ? root.selectedItem.font : root.tool.font
                    leftPadding: Kirigami.Units.mediumSpacing
                    rightPadding: leftPadding
                    color: fontButton.enabled
                        ? (root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText)
                        : (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText)
                    font.family: currentFont.family
                    font.styleName: currentFont.styleName
                    Binding {
                        target: fontButtonLabel
                        property: "font.pixelSize"
                        value: 15
                        when: root.visionHud
                    }
                    text: font.styleName !== "" ?
                        i18ncp("%2 font family, %3 font style name, %1 font point size", "%2 %3 %1pt", "%2 %3 %1pts", currentFont.pointSize, font.family, font.styleName) :
                        i18ncp("%2 font family %1 font point size", "%2 %1pt", "%2 %1pts", currentFont.pointSize, font.family)
                    elide: Text.ElideNone
                    wrapMode: Text.NoWrap
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: root.openFontPopover(fontButton)
            }

            ToolButton {
                id: fontColorBtn
                anchors.verticalCenter: parent.verticalCenter
                display: QQC.ToolButton.IconOnly
                toolTipText: i18n("Font Color")
                Rectangle {
                    id: colorRect
                    anchors.centerIn: parent
                    width: root.visionHud ? 22 : Kirigami.Units.gridUnit
                    height: width
                    radius: height / 2
                    color: root.useSelectionOptions ? root.selectedItem.fontColor : root.tool.fontColor
                    border.color: Qt.rgba(parent.palette.windowText.r,
                                          parent.palette.windowText.g,
                                          parent.palette.windowText.b, 0.5)
                    border.width: 1
                }
                onClicked: root.openColorPopover(AnnotationTool.FontOption, fontColorBtn)
            }
        }
    }

    OptionSeparator {
        visible: fontLoader.visible && (numberLoader.visible || shadowCheckBox.visible)
    }

    Loader { // stroke
        id: numberLoader
        visible: active
        active: root.options & AnnotationTool.NumberOption
        sourceComponent: Row {
            spacing: root.spacing

            OptionLabel {
                leftPadding: root.mirrored ? 0 : parent.spacing
                rightPadding: root.mirrored ? parent.spacing : 0
                width: root.rounded(implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Number:")
            }

            PropertySpinBox {
                id: spinBox
                readonly property int number: root.useSelectionOptions ? root.selectedItem.number : root.tool.number
                anchors.verticalCenter: parent.verticalCenter
                function setNumber() {
                    if (root.useSelectionOptions && root.selectedItem.number !== spinBox.value) {
                        root.selectedItem.number = spinBox.value
                        commitChangesTimer.restart()
                    } else {
                        root.tool.number = spinBox.value
                    }
                }
                from: -99
                to: Math.max(999, number + 1)
                stepSize: 1
                value: number
                Kos.KosToolTip {
                    target: spinBox
                    text: i18n("Number for number annotations")
                    hovered: spinBox.hovered
                    showOnFocus: false
                    darkAppearance: root.visionHud ? true : Kos.AppTheme.dark
                    reduceTransparency: !Settings.useLiquidMaterial
                    delay: 350
                    font.pixelSize: 12
                    cornerRadius: 10
                }
                // not using onValueModified because of https://bugreports.qt.io/browse/QTBUG-91281
                onValueChanged: Qt.callLater(setNumber)
                Binding {
                    target: spinBox.contentItem
                    property: "horizontalAlignment"
                    value: Text.AlignRight
                    restoreMode: Binding.RestoreNone
                }
                TextContextMenuConnection {
                    target: spinBox.contentItem
                }
            }
        }
    }

    OptionSeparator {
        visible: numberLoader.visible && shadowCheckBox.visible
    }

    PropertyCheckBox {
        id: shadowCheckBox
        visible: root.options & AnnotationTool.ShadowOption
        text: i18n("Shadow")
        checked: {
            if (root.tool.type === AnnotationTool.TextTool && root.selectedItem.options & AnnotationTool.TextOption) {
                return root.tool.shadow;
            } else if (root.useSelectionOptions) {
                return root.selectedItem.shadow;
            } else {
                return root.tool.shadow;
            }
        }
        onToggled: {
            let changed = false
            if (root.tool.type === AnnotationTool.TextTool && root.selectedItem.options & AnnotationTool.TextOption) {
                changed = root.selectedItem.shadow !== checked
                root.selectedItem.shadow = checked;
                root.tool.shadow = checked;
            } else if (root.useSelectionOptions) {
                changed = root.selectedItem.shadow !== checked
                root.selectedItem.shadow = checked;
            } else {
                root.tool.shadow = checked;
            }
            if (changed) {
                commitChangesTimer.restart();
            }
        }
    }

    Kos.LiquidColorPopover {
        id: colorPopover
        property int activeOption: AnnotationTool.NoOptions
        visionHud: root.visionHud
        visionSourceItem: root.visionSourceItem
        reduceTransparency: !Settings.useLiquidMaterial
        onColorSelected: newColor => root.applyColorForOption(activeOption, newColor)
    }

    Kos.LiquidFontPopover {
        id: fontPopover
        visionHud: root.visionHud
        visionSourceItem: root.visionSourceItem
        reduceTransparency: !Settings.useLiquidMaterial
        onFontSelected: newFont => root.applySelectedFont(newFont)
    }
}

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
    readonly property bool visionHud: {
        for (let p = root.parent; p; p = p.parent) {
            if (p.visionSourceItem !== undefined) {
                return p.visionSourceItem !== null
            }
        }
        return false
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
        implicitHeight: QmlUtils.toolbarButtonHeight
        implicitWidth: root.verticalLayout ? Math.max(96, implicitContentWidth + leftPadding + rightPadding) : implicitContentWidth + leftPadding + rightPadding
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

    component PropertySpinBox: QQC.SpinBox {
        id: propertySpinBox
        implicitHeight: QmlUtils.toolbarButtonHeight
        leftPadding: down.indicator ? down.indicator.width + 4 : 26
        rightPadding: up.indicator ? up.indicator.width + 4 : 26
        Kirigami.Theme.inherit: false
        Kirigami.Theme.textColor: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
        Kirigami.Theme.backgroundColor: root.visionHud ? Qt.rgba(1, 1, 1, 0.12) : Kos.AppTheme.fieldSurface
        palette.text: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
        palette.buttonText: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
        palette.windowText: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
        down.indicator: Rectangle {
            x: 2
            y: 2
            width: propertySpinBox.height - 4
            height: propertySpinBox.height - 4
            radius: 6
            color: propertySpinBox.down.pressed
                ? (root.visionHud ? Qt.rgba(1, 1, 1, 0.22) : Qt.alpha(Kos.AppTheme.paletteText, 0.14))
                : propertySpinBox.down.hovered
                    ? (root.visionHud ? Qt.rgba(1, 1, 1, 0.14) : Qt.alpha(Kos.AppTheme.paletteText, 0.08))
                    : "transparent"
            QQC.Label {
                anchors.centerIn: parent
                text: "−"
                font.pixelSize: 14
                font.weight: Font.Medium
                color: propertySpinBox.enabled && propertySpinBox.value > propertySpinBox.from
                    ? (root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText)
                    : (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText)
            }
        }
        up.indicator: Rectangle {
            x: propertySpinBox.width - width - 2
            y: 2
            width: propertySpinBox.height - 4
            height: propertySpinBox.height - 4
            radius: 6
            color: propertySpinBox.up.pressed
                ? (root.visionHud ? Qt.rgba(1, 1, 1, 0.22) : Qt.alpha(Kos.AppTheme.paletteText, 0.14))
                : propertySpinBox.up.hovered
                    ? (root.visionHud ? Qt.rgba(1, 1, 1, 0.14) : Qt.alpha(Kos.AppTheme.paletteText, 0.08))
                    : "transparent"
            QQC.Label {
                anchors.centerIn: parent
                text: "+"
                font.pixelSize: 14
                font.weight: Font.Medium
                color: propertySpinBox.enabled && propertySpinBox.value < propertySpinBox.to
                    ? (root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText)
                    : (root.visionHud ? Qt.rgba(1, 1, 1, 0.36) : Kos.AppTheme.disabledText)
            }
        }
        background: Rectangle {
            radius: 8
            color: root.visionHud ? Qt.rgba(1, 1, 1, 0.12) : Kos.AppTheme.fieldSurface
            border.width: 1
            border.color: propertySpinBox.activeFocus ? Kos.AppTheme.accent
                : (root.visionHud ? Qt.rgba(1, 1, 1, 0.22) : Kos.AppTheme.border)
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
                QQC.ToolTip.text: i18n("Stroke Width")
                QQC.ToolTip.visible: hovered
                QQC.ToolTip.delay: Kirigami.Units.toolTipDelay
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
                anchors.verticalCenter: parent.verticalCenter
                display: QQC.ToolButton.IconOnly
                QQC.ToolTip.text: i18n("Stroke Color")
                Rectangle { // should we use some kind of image provider instead?
                    id: colorRect
                    anchors.centerIn: parent
                    width: Kirigami.Units.gridUnit
                    height: Kirigami.Units.gridUnit
                    radius: height / 2
                    color: root.useSelectionOptions ? root.selectedItem.strokeColor : root.tool.strokeColor
                    border.color: Qt.rgba(parent.palette.windowText.r,
                                          parent.palette.windowText.g,
                                          parent.palette.windowText.b, 0.5)
                    border.width: 1
                }
                onClicked: {
                    contextWindow.showColorDialog(AnnotationTool.StrokeOption)
                }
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
                anchors.verticalCenter: parent.verticalCenter
                display: QQC.ToolButton.IconOnly
                QQC.ToolTip.text: i18n("Fill Color")
                Rectangle {
                    id: colorRect
                    anchors.centerIn: parent
                    width: Kirigami.Units.gridUnit
                    height: Kirigami.Units.gridUnit
                    radius: height / 2
                    color: root.useSelectionOptions ? root.selectedItem.fillColor : root.tool.fillColor
                    border.color: Qt.rgba(parent.palette.windowText.r,
                                          parent.palette.windowText.g,
                                          parent.palette.windowText.b, 0.5)
                    border.width: 1
                }
                onClicked: {
                    contextWindow.showColorDialog(AnnotationTool.FillOption)
                }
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

            QQC.Label {
                width: root.rounded(implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                color: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
                text: i18nc("@label:slider strength of effect", "Strength:")
            }

            PopupSlider {
                id: slider
                readonly property real strength: root.useSelectionOptions ? root.selectedItem.strength : root.tool.strength
                anchors.verticalCenter: parent.verticalCenter
                materialForm: false
                implicitWidth: 140
                implicitHeight: QmlUtils.toolbarButtonHeight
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
                QQC.ToolTip.text: i18nc("@info:tooltip", "The strength of the effect.")
                QQC.ToolTip.visible: _hovered
                QQC.ToolTip.delay: Kirigami.Units.toolTipDelay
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

            QQC.Label {
                leftPadding: root.mirrored ? 0 : parent.spacing
                rightPadding: root.mirrored ? parent.spacing : 0
                width: root.rounded(implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: i18n("Font:")
            }

            ToolButton {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: root.rounded(implicitContentWidth)
                display: QQC.ToolButton.TextOnly
                contentItem: QQC.Label {
                    readonly property font currentFont: root.useSelectionOptions ? root.selectedItem.font : root.tool.font
                    leftPadding: Kirigami.Units.mediumSpacing
                    rightPadding: leftPadding
                    font.family: currentFont.family
                    font.styleName: currentFont.styleName
                    text: font.styleName !== "" ?
                        i18ncp("%2 font family, %3 font style name, %1 font point size", "%2 %3 %1pt", "%2 %3 %1pts", currentFont.pointSize, font.family, font.styleName) :
                        i18ncp("%2 font family %1 font point size", "%2 %1pt", "%2 %1pts", currentFont.pointSize, font.family)
                    elide: Text.ElideNone
                    wrapMode: Text.NoWrap
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: contextWindow.showFontDialog()
            }

            ToolButton {
                anchors.verticalCenter: parent.verticalCenter
                display: QQC.ToolButton.IconOnly
                QQC.ToolTip.text: i18n("Font Color")
                Rectangle {
                    id: colorRect
                    anchors.centerIn: parent
                    width: Kirigami.Units.gridUnit
                    height: Kirigami.Units.gridUnit
                    radius: height / 2
                    color: root.useSelectionOptions ? root.selectedItem.fontColor : root.tool.fontColor
                    border.color: Qt.rgba(parent.palette.windowText.r,
                                          parent.palette.windowText.g,
                                          parent.palette.windowText.b, 0.5)
                    border.width: 1
                }
                onClicked: {
                    contextWindow.showColorDialog(AnnotationTool.FontOption)
                }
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

            QQC.Label {
                leftPadding: root.mirrored ? 0 : parent.spacing
                rightPadding: root.mirrored ? parent.spacing : 0
                width: root.rounded(implicitWidth)
                anchors.verticalCenter: parent.verticalCenter
                color: root.visionHud ? "#F5F7FA" : Kos.AppTheme.paletteText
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
                QQC.ToolTip.text: i18n("Number for number annotations")
                QQC.ToolTip.visible: hovered
                QQC.ToolTip.delay: Kirigami.Units.toolTipDelay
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
}

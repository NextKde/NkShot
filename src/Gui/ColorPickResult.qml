/* SPDX-FileCopyrightText: 2026 NextKde
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import Kos.Icons as Symbols

Item {
    id: root
    width: 336
    height: 444

    readonly property color baseColor: colorResultWindow.initialColor
    property color activeColor: baseColor
    property string copiedTag: ""

    readonly property bool isDarkTheme: Kos.AppTheme.dark
    readonly property color shellFill: isDarkTheme ? "#181A20" : "#F8F9FC"
    readonly property color shellBorder: isDarkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color cardSurface: isDarkTheme ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)
    readonly property color cardSurfaceHover: isDarkTheme ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.075)
    readonly property color cardBorder: isDarkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color fgPrimary: isDarkTheme ? "#F5F7FA" : "#14161A"
    readonly property color fgSecondary: isDarkTheme ? Qt.rgba(1, 1, 1, 0.56) : Qt.rgba(0, 0, 0, 0.54)

    readonly property real activeLuma: relativeLuminance(activeColor)
    readonly property color swatchInk: activeLuma > 0.34 ? "#14161A" : "#FFFFFF"
    readonly property color swatchInkMuted: activeLuma > 0.34 ? Qt.rgba(20 / 255, 22 / 255, 26 / 255, 0.72) : Qt.rgba(1, 1, 1, 0.78)
    readonly property color swatchPillBg: activeLuma > 0.34 ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color swatchPillBorder: activeLuma > 0.34 ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.22)

    readonly property string hexStr: toHex(activeColor)
    readonly property string rgbStr: toRgb(activeColor)
    readonly property string hslStr: toHsl(activeColor)
    readonly property string oklchStr: toOklch(activeColor)
    readonly property string contrastSummary: {
        const whiteRatio = (1.0 + 0.05) / (activeLuma + 0.05)
        const blackRatio = (activeLuma + 0.05) / (0.0 + 0.05)
        const useBlack = blackRatio >= whiteRatio
        const best = Math.max(whiteRatio, blackRatio)
        const grade = best >= 7.0 ? "AAA" : (best >= 4.5 ? "AA" : (best >= 3.0 ? "AA+" : "Low"))
        return `${useBlack ? "B" : "W"} ${best.toFixed(1)}:1 · ${grade}`
    }
    readonly property string colorCharacter: {
        const hsl = rgbToHsl(activeColor)
        const lumaPct = Math.round(activeLuma * 100)
        if (hsl.s < 0.08) {
            if (hsl.l > 0.90) return `Pure White · ${lumaPct}% Luma`
            if (hsl.l < 0.12) return `Obsidian · ${lumaPct}% Luma`
            return `Neutral Gray · ${lumaPct}% Luma`
        }
        const h = hsl.h
        let family = "Red"
        if (h >= 15 && h < 42) family = "Amber"
        else if (h >= 42 && h < 68) family = "Gold"
        else if (h >= 68 && h < 150) family = "Emerald"
        else if (h >= 150 && h < 192) family = "Teal"
        else if (h >= 192 && h < 228) family = "Cyan"
        else if (h >= 228 && h < 262) family = "Azure"
        else if (h >= 262 && h < 296) family = "Violet"
        else if (h >= 296 && h < 338) family = "Magenta"
        return `${family} · ${lumaPct}% Luma`
    }

    Behavior on activeColor {
        ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    Timer {
        id: copiedResetTimer
        interval: 1200
        onTriggered: root.copiedTag = ""
    }

    function flashCopy(tag, value) {
        colorResultWindow.copyText(value)
        copiedTag = tag
        copiedResetTimer.restart()
    }

    function srgbToLinear(c) {
        return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)
    }

    function relativeLuminance(c) {
        return 0.2126 * srgbToLinear(c.r) + 0.7152 * srgbToLinear(c.g) + 0.0722 * srgbToLinear(c.b)
    }

    function toHex(c) {
        const b = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).toUpperCase().padStart(2, "0")
        return "#" + b(c.r) + b(c.g) + b(c.b)
    }

    function toRgb(c) {
        return `rgb(${Math.round(c.r * 255)}, ${Math.round(c.g * 255)}, ${Math.round(c.b * 255)})`
    }

    function rgbToHsl(c) {
        const r = c.r, g = c.g, b = c.b
        const max = Math.max(r, g, b), min = Math.min(r, g, b)
        const l = (max + min) / 2
        if (max === min) return { h: 0, s: 0, l: l }
        const d = max - min
        const s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
        let h = 0
        if (max === r) h = (g - b) / d + (g < b ? 6 : 0)
        else if (max === g) h = (b - r) / d + 2
        else h = (r - g) / d + 4
        return { h: (h * 60) % 360, s: s, l: l }
    }

    function hslToColor(h, s, l) {
        const hn = (((h % 360) + 360) % 360) / 360
        const sn = Math.max(0, Math.min(1, s))
        const ln = Math.max(0, Math.min(1, l))
        if (sn === 0) return Qt.rgba(ln, ln, ln, 1)
        const q = ln < 0.5 ? ln * (1 + sn) : ln + sn - ln * sn
        const p = 2 * ln - q
        const hue2rgb = (t) => {
            let x = t
            if (x < 0) x += 1
            if (x > 1) x -= 1
            if (x < 1 / 6) return p + (q - p) * 6 * x
            if (x < 1 / 2) return q
            if (x < 2 / 3) return p + (q - p) * (2 / 3 - x) * 6
            return p
        }
        return Qt.rgba(hue2rgb(hn + 1 / 3), hue2rgb(hn), hue2rgb(hn - 1 / 3), 1)
    }

    function toHsl(c) {
        const hsl = rgbToHsl(c)
        return `hsl(${Math.round(hsl.h)}, ${Math.round(hsl.s * 100)}%, ${Math.round(hsl.l * 100)}%)`
    }

    function toOklch(c) {
        const r = srgbToLinear(c.r), g = srgbToLinear(c.g), b = srgbToLinear(c.b)
        const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        const L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
        const A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
        const B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        const C = Math.sqrt(A * A + B * B)
        let H = (Math.atan2(B, A) * 180 / Math.PI + 360) % 360
        if (C < 0.0005) H = 0
        return `oklch(${(L * 100).toFixed(0)}% ${C.toFixed(2)} ${Math.round(H)})`
    }

    function shiftedShade(deltaL) {
        const hsl = rgbToHsl(root.baseColor)
        return hslToColor(hsl.h, hsl.s, Math.max(0.04, Math.min(0.97, hsl.l + deltaL)))
    }

    function harmonyColor(hueOffset) {
        const hsl = rgbToHsl(root.baseColor)
        return hslToColor(hsl.h + hueOffset, Math.max(0.18, hsl.s), Math.max(0.16, Math.min(0.84, hsl.l)))
    }

    // Floating studio card
    Item {
        id: cardFrame
        anchors.fill: parent

        Rectangle {
            id: cardShell
            anchors.fill: parent
            radius: 0
            color: root.shellFill
            border.width: 0

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12

                // 1. Hero Pantone-style Enamel Swatch Header (draggable + click to copy)
                Rectangle {
                    id: heroSwatch
                    Layout.fillWidth: true
                    Layout.preferredHeight: 146
                    radius: 16
                    color: root.activeColor
                    clip: true

                    // Subtle studio enamel sheen
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.22) }
                            GradientStop { position: 0.45; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.14) }
                        }
                    }

                    // Drag window or click header to copy HEX
                    MouseArea {
                        id: heroMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        property point pressOrigin: Qt.point(0, 0)
                        onPressed: mouse => {
                            pressOrigin = Qt.point(mouse.x, mouse.y)
                        }
                        onPositionChanged: mouse => {
                            if (pressed && (Math.abs(mouse.x - pressOrigin.x) > 4 || Math.abs(mouse.y - pressOrigin.y) > 4)) {
                                colorResultWindow.beginMove()
                            }
                        }
                        onClicked: root.flashCopy("HERO", root.hexStr)
                    }

                    // Top bar: pixel coord + WCAG badge + close button
                    RowLayout {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 10
                        spacing: 6

                        Rectangle {
                            height: 22
                            width: coordBadgeText.implicitWidth + 14
                            radius: 11
                            color: root.swatchPillBg
                            border.width: 1
                            border.color: root.swatchPillBorder
                            Text {
                                id: coordBadgeText
                                anchors.centerIn: parent
                                text: `${colorResultWindow.samplePoint.x}, ${colorResultWindow.samplePoint.y}`
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                font.features: ({ "tnum": 1 })
                                color: root.swatchInk
                            }
                        }

                        Rectangle {
                            height: 22
                            width: wcagText.implicitWidth + 14
                            radius: 11
                            color: root.swatchPillBg
                            border.width: 1
                            border.color: root.swatchPillBorder
                            Text {
                                id: wcagText
                                anchors.centerIn: parent
                                text: root.contrastSummary
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                font.features: ({ "tnum": 1 })
                                color: root.swatchInk
                            }
                        }

                        Item { Layout.fillWidth: true }

                        ViewerWindowControls {
                            targetWindow: colorResultWindow
                            maximizeMode: true
                            actions: ["close"]
                            circleSize: 16
                            buttonWidth: 24
                            buttonHeight: 24
                        }
                    }

                    // Bottom hero typography
                    Column {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        spacing: 2

                        Text {
                            text: root.hexStr
                            font.pixelSize: 27
                            font.weight: Font.Bold
                            font.family: "monospace"
                            font.features: ({ "tnum": 1 })
                            color: root.swatchInk
                        }

                        Text {
                            text: root.colorCharacter
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: root.swatchInkMuted
                        }
                    }

                    // Copied micro-toast badge
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        visible: opacity > 0
                        opacity: root.copiedTag.length > 0 ? 1 : 0
                        height: 24
                        width: toastRow.implicitWidth + 16
                        radius: 12
                        color: root.swatchInk
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        Row {
                            id: toastRow
                            anchors.centerIn: parent
                            spacing: 4
                            Symbols.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "checkmark"
                                size: 11
                                color: root.activeColor
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: i18nc("@info", "Copied")
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: root.activeColor
                            }
                        }
                    }
                }

                // 2. Interactive 5-Step Shade & Tint Ribbon
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Text {
                        text: i18nc("@label", "Shades & Tints")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: root.fgSecondary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: 10
                        clip: true
                        border.width: 1
                        border.color: root.cardBorder

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0
                            Repeater {
                                model: [-0.26, -0.13, 0.0, 0.13, 0.26]
                                delegate: Rectangle {
                                    required property real modelData
                                    required property int index
                                    readonly property color stepColor: index === 2 ? root.baseColor : root.shiftedShade(modelData)
                                    readonly property bool selected: root.toHex(stepColor) === root.hexStr
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    color: stepColor

                                    Rectangle {
                                        visible: selected
                                        anchors.centerIn: parent
                                        width: 7
                                        height: 7
                                        radius: 3.5
                                        color: root.relativeLuminance(stepColor) > 0.34 ? "#14161A" : "#FFFFFF"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.activeColor = stepColor
                                            root.flashCopy("SHADE_" + index, root.toHex(stepColor))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. 2x2 Format Grid (HEX / RGB / HSL / OKLCH)
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            { tag: "HEX", value: root.hexStr },
                            { tag: "RGB", value: root.rgbStr },
                            { tag: "HSL", value: root.hslStr },
                            { tag: "OKLCH", value: root.oklchStr }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isJustCopied: root.copiedTag === modelData.tag
                            Layout.fillWidth: true
                            Layout.preferredHeight: 48
                            radius: 12
                            color: isJustCopied
                                ? Qt.alpha(root.activeColor, root.isDarkTheme ? 0.24 : 0.16)
                                : (tileMouse.containsMouse ? root.cardSurfaceHover : root.cardSurface)
                            border.width: 1
                            border.color: isJustCopied ? root.activeColor : root.cardBorder

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 2

                                RowLayout {
                                    width: parent.width
                                    Text {
                                        text: modelData.tag
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: isJustCopied ? root.fgPrimary : root.fgSecondary
                                    }
                                    Item { Layout.fillWidth: true }
                                    Symbols.Icon {
                                        name: isJustCopied ? "checkmark" : "doc_on_doc"
                                        size: 11
                                        color: isJustCopied ? root.fgPrimary : root.fgSecondary
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: isJustCopied ? i18nc("@info", "Copied to clipboard") : modelData.value
                                    font.pixelSize: 11
                                    font.family: "monospace"
                                    font.features: ({ "tnum": 1 })
                                    color: root.fgPrimary
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.flashCopy(modelData.tag, modelData.value)
                            }
                        }
                    }
                }

                // 4. Harmonies Strip + Footer Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: i18nc("@label", "Harmonies")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: root.fgSecondary
                    }

                    Row {
                        spacing: 6
                        Repeater {
                            model: [
                                { offset: 180, label: "Complement" },
                                { offset: -30, label: "Analogous -" },
                                { offset: 30, label: "Analogous +" },
                                { offset: 120, label: "Triadic" }
                            ]
                            delegate: Item {
                                id: harmonyItem
                                required property var modelData
                                readonly property color hColor: root.harmonyColor(modelData.offset)
                                readonly property string hHex: root.toHex(hColor)
                                width: 22
                                height: 22

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: hMouse.containsMouse ? 22 : 18
                                    height: width
                                    radius: width / 2
                                    color: hColor
                                    border.width: root.hexStr === hHex ? 2 : 1
                                    border.color: root.hexStr === hHex ? root.fgPrimary : root.cardBorder
                                    Behavior on width { NumberAnimation { duration: 100 } }
                                }
                                MouseArea {
                                    id: hMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeColor = hColor
                                        root.flashCopy("HARM_" + modelData.offset, hHex)
                                    }
                                }
                                Kos.KosToolTip {
                                    target: harmonyItem
                                    text: `${modelData.label} (${hHex})`
                                    hovered: hMouse.containsMouse
                                    showOnFocus: false
                                    darkAppearance: root.isDarkTheme
                                    delay: 250
                                    font.pixelSize: 11
                                    cornerRadius: 10
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // 5. Bottom Action Pills
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: pickAgainRow.implicitWidth + 24
                        radius: 17
                        color: againMouse.containsMouse ? root.cardSurfaceHover : root.cardSurface
                        border.width: 1
                        border.color: root.cardBorder

                        Row {
                            id: pickAgainRow
                            anchors.centerIn: parent
                            spacing: 6
                            Symbols.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "eyedropper"
                                size: 14
                                color: root.fgPrimary
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: i18nc("@action", "Pick Again")
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: root.fgPrimary
                            }
                        }

                        MouseArea {
                            id: againMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: colorResultWindow.pickAgain()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 17
                        color: copyPrimaryMouse.pressed
                            ? Qt.darker(root.activeColor, 1.12)
                            : copyPrimaryMouse.containsMouse
                                ? Qt.lighter(root.activeColor, 1.07)
                                : root.activeColor

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Symbols.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: root.copiedTag === "PRIMARY" ? "checkmark" : "square_on_square"
                                size: 14
                                color: root.swatchInk
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.copiedTag === "PRIMARY"
                                    ? i18nc("@info", "Copied %1", root.hexStr)
                                    : i18nc("@action", "Copy %1", root.hexStr)
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: root.swatchInk
                            }
                        }

                        MouseArea {
                            id: copyPrimaryMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.flashCopy("PRIMARY", root.hexStr)
                        }
                    }
                }
            }
        }
    }
}

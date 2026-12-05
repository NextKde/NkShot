// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Window
import Kos.Ui as Kos
import Kos.Icons as Symbols
import org.kde.spectacle.private

QQC.Pane {
    id: root
    objectName: "nkshotSettingsPage"
    padding: 0

    property int currentTab: 0
    property string recordingActionId: ""

    readonly property bool dark: Kos.AppTheme.dark
    readonly property color toolbarBg: dark ? "#2A2A2C" : "#ECECF0"
    readonly property color toolbarBorder: dark ? "#3D3D40" : "#D6D6DC"
    readonly property color canvasBg: dark ? "#1E1E1E" : "#F2F2F7"
    readonly property color cardBg: dark ? "#28282B" : "#FFFFFF"
    readonly property color rowSeparator: dark ? "#38383C" : "#E5E5EA"

    readonly property var uiLanguageOptions: [
        { code: "", label: i18nc("@item:inlistbox", "Follow system") },
        { code: "zh_CN", label: "简体中文" },
        { code: "en_US", label: "English" }
    ]
    readonly property var launchActionValues: [
        Settings.TakeRectangularScreenshot,
        Settings.TakeFullscreenScreenshot,
        Settings.UseLastUsedCapturemode,
        Settings.DoNotTakeScreenshot
    ]
    readonly property var launchActionLabels: [
        i18nc("@item:inlistbox", "Rectangular region"),
        i18nc("@item:inlistbox", "All screens"),
        i18nc("@item:inlistbox", "Use last-used capture mode"),
        i18nc("@item:inlistbox", "Do not take a screenshot")
    ]
    readonly property var printKeyValues: settingsWindow.isWayland
        ? [Settings.TakeNewScreenshot, Settings.StartNewInstance]
        : [Settings.TakeNewScreenshot, Settings.StartNewInstance, Settings.FocusWindow]
    readonly property var printKeyLabels: settingsWindow.isWayland
        ? [
            i18nc("@item:inlistbox", "Take a new screenshot"),
            i18nc("@item:inlistbox", "Open a new NkShot window")
        ]
        : [
            i18nc("@item:inlistbox", "Take a new screenshot"),
            i18nc("@item:inlistbox", "Open a new NkShot window"),
            i18nc("@item:inlistbox", "Focus the existing window")
        ]
    readonly property var clipboardValues: [
        Settings.PostScreenshotDoNothing,
        Settings.PostScreenshotCopyImage,
        Settings.PostScreenshotCopyLocation
    ]
    readonly property var clipboardLabels: [
        i18nc("@item:inlistbox", "Do nothing"),
        i18nc("@item:inlistbox", "Copy image to clipboard"),
        i18nc("@item:inlistbox", "Copy file location to clipboard")
    ]
    readonly property var rememberRectValues: [
        Settings.Never,
        Settings.Always,
        Settings.UntilClosed
    ]
    readonly property var rememberRectLabels: [
        i18nc("@item:inlistbox", "Never"),
        i18nc("@item:inlistbox", "Always"),
        i18nc("@item:inlistbox", "Until NkShot closes")
    ]
    readonly property var magnifierValues: [
        Settings.ShowMagnifierNever,
        Settings.ShowMagnifierAlways,
        Settings.ShowMagnifierShiftHeld
    ]
    readonly property var magnifierLabels: [
        i18nc("@item:inlistbox", "Never"),
        i18nc("@item:inlistbox", "Always"),
        i18nc("@item:inlistbox", "When Shift is held")
    ]

    readonly property int selectedOcrCount: {
        let count = 0
        const opts = settingsWindow.ocrLanguageOptions
        for (let i = 0; i < opts.length; ++i) {
            if (opts[i].checked) count++
        }
        return count
    }

    onCurrentTabChanged: recordingActionId = ""
    onRecordingActionIdChanged: if (recordingActionId.length > 0) keyGrabber.forceActiveFocus()

    Item {
        id: keyGrabber
        visible: root.recordingActionId.length > 0
        focus: visible
        Keys.onPressed: event => {
            if (root.recordingActionId.length === 0) {
                return
            }
            event.accepted = true
            if (event.key === Qt.Key_Escape) {
                root.recordingActionId = ""
                return
            }
            switch (event.key) {
            case Qt.Key_Shift:
            case Qt.Key_Control:
            case Qt.Key_Alt:
            case Qt.Key_AltGr:
            case Qt.Key_Meta:
            case Qt.Key_Super_L:
            case Qt.Key_Super_R:
            case Qt.Key_CapsLock:
            case Qt.Key_NumLock:
            case Qt.Key_ScrollLock:
                return
            }
            settingsWindow.setGlobalShortcut(root.recordingActionId, event.key, event.modifiers)
            root.recordingActionId = ""
        }
    }

    palette.text: Kos.AppTheme.paletteText
    palette.buttonText: Kos.AppTheme.paletteText
    palette.windowText: Kos.AppTheme.paletteText
    background: Rectangle { color: root.canvasBg }

    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    Kos.KosWindowResizeHandles {
        parent: root
        targetWindow: settingsWindow
        LayoutMirroring.enabled: false
    }

    component SettingSelect: Kos.LiquidSelect {
        Layout.preferredWidth: Math.min(210, implicitWidth)
        Layout.minimumWidth: 0
        implicitHeight: 24
        indicatorStyle: "upDown"
        plainTrigger: true
        indicatorBackground: true
        popupMaterialForm: true
        compactPopup: true
        neutralOptionHighlight: true
        popupBorderWidth: 0
        popupShadowEnabled: true
        popupFontWeight: Font.Normal
        materialForm: !Settings.useLiquidMaterial
        appearanceMode: root.dark ? "dark" : "light"
        accentColor: Kos.AppTheme.accent
        focusRingColor: Kos.AppTheme.focusRing
        opacity: enabled ? 1 : 0.55
        textColor: enabled ? Kos.AppTheme.paletteText : Kos.AppTheme.disabledText
        mutedTextColor: enabled ? Kos.AppTheme.mutedText : Kos.AppTheme.disabledText
    }

    component CompactButton: Kos.LiquidActionButton {
        materialForm: true
        implicitHeight: 24
        cornerRadius: 6
        leftPadding: 10
        rightPadding: 10
        topPadding: 0
        bottomPadding: 0
        font.pixelSize: 12
        reduceMotion: Settings.reduceUiMotion
    }

    component MacSettingsGroup: Kos.SettingsGroup {
        backgroundColor: root.cardBg
        titleColor: Kos.AppTheme.mutedText
        titleSpacing: 6
        cornerRadius: 10
        verticalPadding: 2
        titleFont.pixelSize: 12
        titleFont.weight: Font.DemiBold
        Component.onCompleted: {
            background.border.width = 1
            background.border.color = Qt.binding(() => root.rowSeparator)
        }
    }

    component MacSettingsItem: Kos.SettingsItem {
        titleColor: Kos.AppTheme.paletteText
        descriptionColor: Kos.AppTheme.mutedText
        separatorColor: root.rowSeparator
        minimumRowHeight: 30
        horizontalPadding: 14
        verticalPadding: 6
    }

    component MacSwitch: Kos.SettingsSwitch {
        reduceMotion: Settings.reduceUiMotion
    }

    component TopTabButton: Item {
        id: tabItem
        required property int tabIndex
        required property string iconName
        required property string title
        readonly property bool selected: root.currentTab === tabIndex

        implicitWidth: Math.max(66, tabLabel.implicitWidth + 20)
        implicitHeight: 46
        activeFocusOnTab: true
        Accessible.role: Accessible.PageTab
        Accessible.name: title

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: tabItem.selected
                ? (root.dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.08))
                : tabArea.containsMouse
                    ? (root.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04))
                    : "transparent"
            border.width: tabItem.activeFocus ? 2 : 0
            border.color: Kos.AppTheme.focusRing
        }

        Column {
            anchors.centerIn: parent
            spacing: 2
            Symbols.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: tabItem.iconName
                size: 18
                color: tabItem.selected ? Kos.AppTheme.accent : Kos.AppTheme.mutedText
            }
            QQC.Label {
                id: tabLabel
                anchors.horizontalCenter: parent.horizontalCenter
                text: tabItem.title
                font.pixelSize: 11
                font.weight: tabItem.selected ? Font.DemiBold : Font.Normal
                color: tabItem.selected ? Kos.AppTheme.paletteText : Kos.AppTheme.mutedText
            }
        }

        MouseArea {
            id: tabArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.currentTab = tabItem.tabIndex
                root.forceActiveFocus()
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.currentTab = tabItem.tabIndex
                event.accepted = true
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // macOS Preferences unified top toolbar + centered icon tabs
        Rectangle {
            id: macToolbar
            objectName: "nkshotSettingsToolbar"
            Layout.fillWidth: true
            implicitHeight: 80
            color: root.toolbarBg

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onPressed: settingsWindow.startSystemMove()
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 5
                anchors.bottomMargin: 6
                spacing: 2

                // Titlebar strip: centered title, window controls on the right
                RowLayout {
                    Layout.fillWidth: true
                    implicitHeight: 22
                    spacing: 8

                    Item {
                        implicitWidth: windowControls.implicitWidth
                        implicitHeight: 1
                    }

                    QQC.Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: [
                            i18nc("@title:tab", "General"),
                            i18nc("@title:tab", "Saving"),
                            i18nc("@title:tab", "OCR"),
                            i18nc("@title:tab", "Shortcuts")
                        ][root.currentTab]
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Kos.AppTheme.paletteText
                    }

                    ViewerWindowControls {
                        id: windowControls
                        targetWindow: settingsWindow
                        actions: ["minimize", "close"]
                        maximizeMode: true
                        circleSize: 13
                        buttonWidth: 18
                        buttonHeight: 22
                    }
                }

                // Centered icon-above-label macOS preference tabs
                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10

                    TopTabButton {
                        objectName: "nkshotSettingsTabGeneral"
                        tabIndex: 0
                        iconName: "gear_alt"
                        title: i18nc("@title:tab", "General")
                    }
                    TopTabButton {
                        objectName: "nkshotSettingsTabSaving"
                        tabIndex: 1
                        iconName: "folder"
                        title: i18nc("@title:tab", "Saving")
                    }
                    TopTabButton {
                        objectName: "nkshotSettingsTabOcr"
                        tabIndex: 2
                        iconName: "doc_text_viewfinder"
                        title: i18nc("@title:tab", "OCR")
                    }
                    TopTabButton {
                        objectName: "nkshotSettingsTabShortcuts"
                        tabIndex: 3
                        iconName: "keyboard"
                        title: i18nc("@title:tab", "Shortcuts")
                    }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: root.toolbarBorder
            }
        }

        // Scrollable tab content canvas
        QQC.ScrollView {
            id: contentScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

            StackLayout {
                id: tabStack
                width: contentScroll.availableWidth
                currentIndex: root.currentTab

                // Tab 0: General
                Item {
                    Layout.fillWidth: true
                    implicitHeight: generalCol.implicitHeight + 32

                    ColumnLayout {
                        id: generalCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 14

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Appearance & Language")

                            MacSettingsItem {
                                title: i18nc("@label", "Interface language")
                                description: settingsWindow.uiLanguageRestartNeeded
                                    ? i18nc("@info", "Language preference saved. Restart NkShot to apply.")
                                    : i18nc("@info", "Follow the system locale by default or choose a fixed interface language.")

                                SettingSelect {
                                    objectName: "nkshotSettingsLanguage"
                                    model: root.uiLanguageOptions.map(item => item.label)
                                    currentIndex: {
                                        const cur = Settings.uiLanguage
                                        for (let i = 0; i < root.uiLanguageOptions.length; ++i) {
                                            if (root.uiLanguageOptions[i].code === cur) return i
                                        }
                                        return 0
                                    }
                                    onActivated: index => settingsWindow.setUiLanguage(root.uiLanguageOptions[index].code)
                                    Accessible.name: i18nc("@label", "Interface language")
                                }
                            }

                            MacSettingsItem {
                                objectName: "nkshotSettingLiquidMaterial"
                                title: i18nc("@label", "Liquid glass material")
                                description: i18nc("@info", "Use translucent frosted glass on floating capture bars and menus.")

                                MacSwitch {
                                    objectName: "nkshotSwitchLiquidMaterial"
                                    accessibleName: i18nc("@label", "Liquid glass material")
                                    checked: Settings.useLiquidMaterial
                                    onToggled: value => {
                                        Settings.useLiquidMaterial = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }

                            MacSettingsItem {
                                objectName: "nkshotSettingReduceMotion"
                                title: i18nc("@label", "Reduce animations")
                                description: i18nc("@info", "Minimize sliding and spring animations on floating controls.")

                                MacSwitch {
                                    objectName: "nkshotSwitchReduceMotion"
                                    accessibleName: i18nc("@label", "Reduce animations")
                                    checked: Settings.reduceUiMotion
                                    onToggled: value => {
                                        Settings.reduceUiMotion = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }
                        }

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Capture Behavior")

                            MacSettingsItem {
                                title: i18nc("@label", "When NkShot launches")
                                SettingSelect {
                                    model: root.launchActionLabels
                                    currentIndex: Math.max(0, root.launchActionValues.indexOf(Settings.launchAction))
                                    onActivated: index => {
                                        Settings.launchAction = root.launchActionValues[index]
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "When NkShot launches")
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "When Print key is pressed while running")
                                SettingSelect {
                                    model: root.printKeyLabels
                                    currentIndex: Math.max(0, root.printKeyValues.indexOf(Settings.printKeyRunningAction))
                                    onActivated: index => {
                                        Settings.printKeyRunningAction = root.printKeyValues[index]
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "When Print key is pressed while running")
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "After taking a screenshot")
                                SettingSelect {
                                    model: root.clipboardLabels
                                    currentIndex: Math.max(0, root.clipboardValues.indexOf(Settings.clipboardGroup))
                                    onActivated: index => {
                                        Settings.clipboardGroup = root.clipboardValues[index]
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "After taking a screenshot")
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Save screenshot automatically")
                                description: i18nc("@info", "Write screenshots straight to your default folder.")
                                MacSwitch {
                                    accessibleName: i18nc("@label", "Save screenshot automatically")
                                    checked: Settings.autoSaveImage
                                    onToggled: value => {
                                        Settings.autoSaveImage = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Play shutter sound")
                                MacSwitch {
                                    accessibleName: i18nc("@label", "Play shutter sound")
                                    checked: Settings.playShutterSound
                                    onToggled: value => {
                                        Settings.playShutterSound = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Floating thumbnail duration")
                                description: i18nc("@info", "Seconds the quick preview stays in the bottom-right corner.")

                                Kos.LiquidSpinBox {
                                    implicitWidth: 96
                                    implicitHeight: 24
                                    from: 1
                                    to: 300
                                    value: Settings.captureThumbnailSeconds
                                    textFromValue: (val) => i18nc("@item:valuesuffix %1 seconds", "%1 s", val)
                                    valueFromText: (txt) => {
                                        const parsed = parseInt(txt)
                                        return isNaN(parsed) ? Settings.captureThumbnailSeconds : parsed
                                    }
                                    onValueModified: {
                                        Settings.captureThumbnailSeconds = value
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Floating thumbnail duration")
                                }
                            }
                        }

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Region Selection")

                            MacSettingsItem {
                                title: i18nc("@label", "Accept region on mouse release")
                                description: i18nc("@info", "Capture immediately when you finish dragging a region.")
                                MacSwitch {
                                    accessibleName: i18nc("@label", "Accept region on mouse release")
                                    checked: Settings.useReleaseToCapture
                                    onToggled: value => {
                                        Settings.useReleaseToCapture = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Remember selected area")
                                SettingSelect {
                                    model: root.rememberRectLabels
                                    currentIndex: Math.max(0, root.rememberRectValues.indexOf(Settings.rememberSelectionRect))
                                    onActivated: index => {
                                        Settings.rememberSelectionRect = root.rememberRectValues[index]
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Remember selected area")
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Show pixel magnifier")
                                SettingSelect {
                                    model: root.magnifierLabels
                                    currentIndex: Math.max(0, root.magnifierValues.indexOf(Settings.showMagnifier))
                                    onActivated: index => {
                                        Settings.showMagnifier = root.magnifierValues[index]
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Show pixel magnifier")
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Use light selection mask")
                                description: i18nc("@info", "Brighten unselected screen areas instead of dimming them.")
                                MacSwitch {
                                    accessibleName: i18nc("@label", "Use light selection mask")
                                    checked: Settings.useLightMaskColor
                                    onToggled: value => {
                                        Settings.useLightMaskColor = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }
                        }
                    }
                }

                // Tab 1: Saving (Image & Video)
                Item {
                    Layout.fillWidth: true
                    implicitHeight: savingCol.implicitHeight + 32

                    ColumnLayout {
                        id: savingCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 14

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Image Saving")

                            MacSettingsItem {
                                title: i18nc("@label", "Save location")
                                description: settingsWindow.urlToDisplayPath(Settings.imageSaveLocation)

                                CompactButton {
                                    text: i18nc("@action", "Choose…")
                                    onClicked: settingsWindow.chooseImageSaveLocation()
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Default image format")
                                SettingSelect {
                                    objectName: "nkshotSettingsImageFormat"
                                    model: settingsWindow.imageFormats
                                    currentIndex: Math.max(0, settingsWindow.imageFormats.indexOf(Settings.preferredImageFormat.toUpperCase()))
                                    onActivated: index => {
                                        Settings.preferredImageFormat = settingsWindow.imageFormats[index]
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Default image format")
                                }
                            }

                            MacSettingsItem {
                                readonly property bool qualityEnabled: settingsWindow.imageFormatSupportsQuality(Settings.preferredImageFormat)
                                enabled: qualityEnabled
                                title: i18nc("@label", "Compression quality")
                                description: qualityEnabled
                                    ? i18nc("@info", "Higher quality produces larger lossy image files.")
                                    : i18nc("@info", "Selected format uses lossless compression.")

                                RowLayout {
                                    spacing: 8
                                    QQC.Label {
                                        Layout.preferredWidth: 34
                                        horizontalAlignment: Text.AlignRight
                                        text: Settings.imageCompressionQuality + "%"
                                        font.pixelSize: 11
                                        color: Kos.AppTheme.mutedText
                                    }
                                    Kos.LiquidSlider {
                                        objectName: "nkshotSettingsCompressionSlider"
                                        Layout.preferredWidth: 150
                                        Layout.minimumWidth: 80
                                        Layout.preferredHeight: 24
                                        thumbWidth: 26
                                        thumbHeight: 14
                                        trackHeight: 4
                                        value: Settings.imageCompressionQuality / 100
                                        appearanceMode: root.dark ? "dark" : "light"
                                        accentColor: Kos.AppTheme.accent
                                        materialForm: !Settings.useLiquidMaterial
                                        reduceMotion: Settings.reduceUiMotion
                                        onPreviewChanged: val => {
                                            Settings.imageCompressionQuality = Math.round(val * 100)
                                        }
                                        onCommitRequested: val => {
                                            Settings.imageCompressionQuality = Math.round(val * 100)
                                            settingsWindow.saveSettings()
                                        }
                                        Accessible.name: i18nc("@label", "Compression quality")
                                    }
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Filename template")
                                description: i18nc("@info", "Preview: %1", settingsWindow.previewImageFilename(imageTemplateField.text, Settings.preferredImageFormat))

                                Kos.SettingsTextField {
                                    id: imageTemplateField
                                    Layout.preferredWidth: 200
                                    implicitHeight: 24
                                    filled: true
                                    text: Settings.imageFilenameTemplate
                                    onTextEdited: {
                                        Settings.imageFilenameTemplate = text
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Image filename template")
                                }
                            }
                        }

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Video Saving")

                            MacSettingsItem {
                                title: i18nc("@label", "Save location")
                                description: settingsWindow.urlToDisplayPath(Settings.videoSaveLocation)

                                CompactButton {
                                    text: i18nc("@action", "Choose…")
                                    onClicked: settingsWindow.chooseVideoSaveLocation()
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Default video format")
                                SettingSelect {
                                    readonly property var formats: settingsWindow.videoFormats
                                    model: formats.map(entry => entry.label)
                                    currentIndex: {
                                        const cur = Settings.preferredVideoFormat
                                        for (let i = 0; i < formats.length; ++i) {
                                            if (formats[i].format === cur) return i
                                        }
                                        return 0
                                    }
                                    onActivated: index => {
                                        Settings.preferredVideoFormat = formats[index].format
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Default video format")
                                }
                            }

                            MacSettingsItem {
                                title: i18nc("@label", "Filename template")
                                description: i18nc("@info", "Preview: %1", settingsWindow.previewVideoFilename(videoTemplateField.text, Settings.preferredVideoFormat))

                                Kos.SettingsTextField {
                                    id: videoTemplateField
                                    Layout.preferredWidth: 200
                                    implicitHeight: 24
                                    filled: true
                                    text: Settings.videoFilenameTemplate
                                    onTextEdited: {
                                        Settings.videoFilenameTemplate = text
                                        settingsWindow.saveSettings()
                                    }
                                    Accessible.name: i18nc("@label", "Video filename template")
                                }
                            }
                        }
                    }
                }

                // Tab 2: OCR
                Item {
                    Layout.fillWidth: true
                    implicitHeight: ocrCol.implicitHeight + 32

                    ColumnLayout {
                        id: ocrCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 14

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Local Text Recognition (OCR)")

                            MacSettingsItem {
                                visible: !settingsWindow.ocrAvailable
                                title: i18nc("@info", "OCR is unavailable")
                                description: i18nc("@info", "Install Tesseract and its language packs to extract text from screenshots locally.")
                            }

                            MacSettingsItem {
                                visible: settingsWindow.ocrAvailable
                                title: i18nc("@label", "Close window after text extraction")
                                description: i18nc("@info", "Skip auto-saving and dismiss capture after OCR completes.")
                                MacSwitch {
                                    accessibleName: i18nc("@label", "Close window after text extraction")
                                    checked: Settings.closeAfterOcr
                                    onToggled: value => {
                                        Settings.closeAfterOcr = value
                                        settingsWindow.saveSettings()
                                    }
                                }
                            }
                        }

                        MacSettingsGroup {
                            visible: settingsWindow.ocrAvailable
                            title: i18nc("@title:group", "Recognition Languages (%1 / 4)", root.selectedOcrCount)

                            Repeater {
                                model: settingsWindow.ocrLanguageOptions
                                delegate: MacSettingsItem {
                                    required property var modelData
                                    title: modelData.name
                                    description: modelData.code
                                    enabled: !settingsWindow.ocrBusy
                                        && (modelData.checked ? root.selectedOcrCount > 1 : root.selectedOcrCount < 4)

                                    MacSwitch {
                                        accessibleName: modelData.name
                                        checked: modelData.checked
                                        onToggled: value => settingsWindow.setOcrLanguageEnabled(modelData.code, value)
                                    }
                                }
                            }
                        }
                    }
                }

                // Tab 3: Global Shortcuts
                Item {
                    Layout.fillWidth: true
                    implicitHeight: shortcutsCol.implicitHeight + 32

                    ColumnLayout {
                        id: shortcutsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            QQC.Label {
                                Layout.fillWidth: true
                                text: root.recordingActionId.length > 0
                                    ? i18nc("@info", "Press any key combination now, or press Esc to cancel.")
                                    : i18nc("@info", "Click a shortcut pill to assign a global key combination.")
                                font.pixelSize: 11
                                color: root.recordingActionId.length > 0 ? Kos.AppTheme.accent : Kos.AppTheme.mutedText
                                wrapMode: Text.Wrap
                            }
                            CompactButton {
                                objectName: "nkshotSettingsResetShortcuts"
                                text: i18nc("@action", "Reset defaults")
                                onClicked: {
                                    root.recordingActionId = ""
                                    settingsWindow.resetGlobalShortcuts()
                                }
                            }
                        }

                        MacSettingsGroup {
                            title: i18nc("@title:group", "Global Shortcuts")

                            Repeater {
                                model: settingsWindow.shortcuts
                                delegate: MacSettingsItem {
                                    required property var modelData
                                    readonly property bool recording: root.recordingActionId === modelData.id
                                    title: modelData.name

                                    RowLayout {
                                        spacing: 6

                                        CompactButton {
                                            objectName: "nkshotShortcut_" + modelData.id
                                            text: recording
                                                ? i18nc("@info", "Press shortcut…")
                                                : (modelData.shortcutText.length > 0 ? modelData.shortcutText : i18nc("@info", "Record"))
                                            highlighted: recording
                                            implicitWidth: Math.max(96, implicitContentWidth + leftPadding + rightPadding)
                                            onClicked: root.recordingActionId = recording ? "" : modelData.id
                                        }

                                        CompactButton {
                                            visible: !recording && modelData.shortcutText.length > 0
                                            iconOnly: true
                                            iconName: "xmark"
                                            implicitWidth: 24
                                            leftPadding: 0
                                            rightPadding: 0
                                            Accessible.name: i18nc("@action", "Clear shortcut")
                                            onClicked: {
                                                root.recordingActionId = ""
                                                settingsWindow.clearGlobalShortcut(modelData.id)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (root.recordingActionId.length > 0) {
                root.recordingActionId = ""
            } else {
                settingsWindow.close()
            }
        }
    }

    Shortcut {
        sequences: [StandardKey.Close]
        onActivated: settingsWindow.close()
    }
}

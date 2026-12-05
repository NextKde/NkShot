/* SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private
import org.kde.kquickimageeditor

/**
 * This page is shown when a screenshot has been taken
 * or accepted from the rectangular region capture mode.
 *
 * - There is a `contextWindow` context property that can be used to
 * access the instance of the ViewerWindow.
 */
EmptyPage {
    id: root
    readonly property Kos.LiquidBackdrop contentBackdrop: editorBackdrop
    focus: true
    palette.windowText: Kos.AppTheme.paletteText
    palette.text: Kos.AppTheme.paletteText
    palette.buttonText: Kos.AppTheme.paletteText
    palette.window: Kos.AppTheme.dark ? "#1C1C1E" : "#F2F2F5"
    palette.base: Kos.AppTheme.contentBackground
    palette.button: Kos.AppTheme.controlBackground
    palette.light: Kos.AppTheme.border
    palette.mid: Kos.AppTheme.border
    background: Rectangle { color: Kos.AppTheme.dark ? "#1C1C1E" : "#F2F2F5" }

    readonly property var hostWindow: Window.window

    function toggleMaximized() {
        if (!hostWindow) return
        if (hostWindow.visibility === Window.Maximized || hostWindow.visibility === Window.FullScreen) {
            hostWindow.showNormal()
        } else {
            hostWindow.showMaximized()
        }
    }

    // Keep the initial image fit framed with breathing room around the ambient stage and floating pills.
    readonly property real titleBarHeight: 52
    readonly property real canvasInset: 12
    readonly property real imageHorizontalInset: 120
    readonly property real imageVerticalInset: 120
    readonly property real minimumWidth: 480
    readonly property real minimumHeight: 320
    readonly property real overlayInset: 16
    readonly property bool editingImage: contextWindow.annotating && !SpectacleCore.videoMode
    readonly property rect imageBounds: {
        const view = contentLoader.item
        if (!view || SpectacleCore.videoMode) return Qt.rect(0, 0, contentItem.width, contentItem.height)
        const rect = view.visibleImageRect
        return Qt.rect(contentLoader.x + rect.x, contentLoader.y + rect.y, rect.width, rect.height)
    }
    readonly property bool verticalTools: height >= 350
    readonly property bool smallImage: {
        const canvas = SpectacleCore.annotationDocument.canvasRect
        const scale = Math.min(Math.max(1, SpectacleCore.annotationDocument.imageDpr),
            contentLoader.width / Math.max(1, canvas.width))
        return canvas.height * scale < 200
    }

    function boundedPosition(position, extent, available) {
        return Math.max(overlayInset, Math.min(position, available - extent - overlayInset))
    }

    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    Kos.KosWindowResizeHandles {
        parent: root
        targetWindow: root.hostWindow
        LayoutMirroring.enabled: false
    }

    Item {
        id: floatingHeader
        objectName: "nkshotViewerTitleBar"
        z: 2
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.titleBarHeight
        readonly property bool captureBusy: SpectacleCore.videoPlatform.isRecording
            || SpectacleCore.videoPlatform.recordingState === VideoPlatform.Rendering

        Item {
            visible: false
            QQC.ToolButton { id: editActionHost; action: EditAction {} }
            QQC.ToolButton { id: copyActionHost; action: CopyImageAction {} }
            QQC.ToolButton { id: saveActionHost; action: SaveAction {} }
        }

        // Transparent titlebar drag region above canvas, below interactive glass islands.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onDoubleClicked: root.toggleMaximized()
            DragHandler {
                target: null
                acceptedButtons: Qt.LeftButton
                onActiveChanged: if (active) {
                    acceptedButtons = root.hostWindow.startSystemMove() ? Qt.NoButton : Qt.LeftButton
                } else {
                    acceptedButtons = Qt.LeftButton
                }
            }
        }

        RowLayout {
            z: 1
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 12
            anchors.bottomMargin: 12
            spacing: 8

            Kos.LiquidActionButton {
                id: copyButton
                objectName: "nkshotCopyImage"
                toolbarAction: true
                iconOnly: true
                materialForm: !Settings.useLiquidMaterial
                backdrop: editorBackdrop
                iconName: "square_on_square"
                enabled: !floatingHeader.captureBusy && copyActionHost.action.enabled
                Accessible.name: copyActionHost.action.text
                Kos.KosToolTip { target: copyButton; text: copyButton.Accessible.name }
                onClicked: copyActionHost.action.trigger()
            }

            Kos.LiquidActionButtonGroup {
                id: historyGroup
                objectName: "nkshotHistoryControls"
                visible: root.editingImage
                materialForm: !Settings.useLiquidMaterial
                backdrop: editorBackdrop
                showDividers: false
                icons: ["arrow_uturn_left", "arrow_uturn_right"]
                labels: [i18nc("@action", "Undo"), i18nc("@action", "Redo")]
                objectNames: ["nkshotUndo", "nkshotRedo"]
                enabledActions: [
                    !floatingHeader.captureBusy && SpectacleCore.annotationDocument.undoStackDepth > 0,
                    !floatingHeader.captureBusy && SpectacleCore.annotationDocument.redoStackDepth > 0
                ]
                onTriggered: index => {
                    if (index === 0) {
                        SpectacleCore.annotationDocument.undo()
                    } else {
                        SpectacleCore.annotationDocument.redo()
                    }
                }
            }

            Item { Layout.fillWidth: true; Layout.minimumWidth: 8 }

            Loader {
                id: zoomLoader
                objectName: "nkshotZoomControl"
                visible: !SpectacleCore.videoMode
                active: visible
                sourceComponent: zoomControlsComponent
            }

            Item { Layout.fillWidth: true; Layout.minimumWidth: 8 }

            Kos.LiquidActionButtonGroup {
                id: moreButton
                objectName: "nkshotViewerActions"
                materialForm: !Settings.useLiquidMaterial
                backdrop: editorBackdrop
                showDividers: false
                icons: ["pencil", "ellipsis"]
                labels: [
                    editActionHost.action.checked ? i18nc("@action", "Hide editing tools") : i18nc("@action", "Show editing tools"),
                    i18nc("@action", "More")
                ]
                objectNames: ["nkshotToggleEditing", "nkshotViewerMore"]
                enabledActions: [
                    !floatingHeader.captureBusy && editActionHost.action.enabled,
                    !floatingHeader.captureBusy
                ]
                checkedActions: [editActionHost.action.checked, moreMenu.visible || ocrLanguageMenu.visible]
                onTriggered: index => {
                    if (index === 0) {
                        editActionHost.action.trigger()
                    } else {
                        moreMenu.open()
                    }
                }
                GlassMenu {
                    id: moreMenu
                    objectName: "nkshotMoreMenu"
                    anchorItem: moreButton
                    preferredSide: "bottom"
                    alignRight: true
                    width: Math.min(276, root.width - 32)
                    GlassMenuItem {
                        action: SaveAsAction {}
                        icon.color: palette.buttonText
                    }
                    GlassMenuItem {
                        objectName: "nkshotExportImageFormatAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: i18nc("@action", "Export JPEG / WebP…")
                        icon.name: "document-save-as"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.resizingImage
                        onTriggered: imageExportPopup.open()
                    }
                    GlassMenuItem {
                        visible: SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        action: CopyLocationAction {}
                        icon.color: palette.buttonText
                    }
                    GlassMenuSeparator { visible: !SpectacleCore.videoMode; height: visible ? implicitHeight : 0 }
                    GlassMenuItem {
                        objectName: "nkshotBeautifyImageAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: contextWindow.resizingImage ? i18nc("@info", "Preparing copy…") : i18nc("@action", "Frame, background and watermark…")
                        icon.name: "color-management"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.resizingImage
                        onTriggered: { if (contextWindow.beginPresentationPreview()) beautifyPopup.open() }
                    }
                    GlassMenuItem {
                        objectName: "nkshotImageAdjustmentsAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: contextWindow.resizingImage ? i18nc("@info", "Preparing copy…") : i18nc("@action", "Adjust light and color…")
                        icon.name: "color-profile"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.resizingImage
                        onTriggered: { if (contextWindow.beginAdjustments()) adjustmentsPopup.open() }
                    }
                    GlassMenuItem {
                        objectName: "nkshotTextCoverAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: contextWindow.resizingImage ? i18nc("@info", "Preparing copy…") : i18nc("@action", "Find and cover text…")
                        icon.name: "view-hidden"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.resizingImage
                        onTriggered: { if (contextWindow.beginTextCover()) textCoverPopup.open() }
                    }
                    GlassMenuItem {
                        objectName: "nkshotResizeImageAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: contextWindow.resizingImage ? i18nc("@info", "Preparing copy…") : i18nc("@action", "Size and orientation…")
                        icon.name: "transform-scale"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.resizingImage
                        onTriggered: { resizePopup.sourceSize = contextWindow.imageSnapshotSize(); resizePopup.open() }
                    }
                    GlassMenuItem {
                        objectName: "nkshotCombineImagesAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: contextWindow.combiningImages ? i18nc("@info", "Combining…") : i18nc("@action", "Combine images…")
                        icon.name: "view-preview"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.combiningImages
                        onTriggered: combinePopup.open()
                    }
                    GlassMenuItem {
                        objectName: "nkshotTask_nkshotOcrLanguageMenu"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: i18nc("@action:menu", "Read from image")
                        icon.name: "document-scan"
                        icon.color: palette.buttonText
                        hasSubMenu: true
                        onTriggered: Qt.callLater(function() { ocrLanguageMenu.open() })
                    }
                    GlassMenuItem {
                        objectName: "nkshotPinImageAction"
                        visible: !SpectacleCore.videoMode
                        height: visible ? implicitHeight : 0
                        text: i18nc("@action", "Pin image")
                        icon.name: "window-pin"
                        icon.color: palette.buttonText
                        onTriggered: contextWindow.pinImage()
                    }
                    GlassMenuSeparator {}
                    GlassMenuItem {
                        objectName: "nkshotOpenMediaAction"
                        text: i18nc("@action", "Open…")
                        icon.name: "document-open"
                        enabled: contextWindow.canOpenMedia
                        onTriggered: contextWindow.openMedia()
                    }
                    GlassMenuItem {
                        objectName: "nkshotRecentMediaAction"
                        text: i18nc("@action", "Recent files…")
                        icon.name: "document-open-recent"
                        enabled: contextWindow.canOpenMedia
                        onTriggered: recentPopup.open()
                    }
                    GlassMenuItem {
                        objectName: "nkshotClipboardImageAction"
                        text: i18nc("@action", "Edit clipboard image…")
                        icon.name: "edit-paste"
                        enabled: contextWindow.canOpenMedia
                        onTriggered: contextWindow.editClipboardImage()
                    }
                    GlassMenuSeparator {}
                    GlassMenuItem {
                        objectName: "nkshotSettingsAction"
                        text: i18nc("@action", "Configure NkShot…")
                        icon.name: "configure"
                        icon.color: palette.buttonText
                        onTriggered: contextWindow.showPreferencesDialog()
                    }
                }
                GlassMenu {
                    id: ocrLanguageMenu
                    objectName: "nkshotOcrLanguageMenu"
                    anchorItem: moreButton
                    preferredSide: "bottom"
                    alignRight: true
                    width: 240
                    property var languages: SpectacleCore.ocrAvailable ? SpectacleCore.ocrAvailableLanguages() : ({})
                    GlassMenuItem {
                        action: OcrAction {}
                        text: i18nc("@action", "Extract text")
                        icon.color: palette.buttonText
                    }
                    GlassMenuSeparator {}
                    Instantiator {
                        model: Object.keys(ocrLanguageMenu.languages).filter(function(code) { return code !== "osd" }).sort()
                        delegate: GlassMenuItem {
                            required property string modelData
                            objectName: "nkshotOcrLanguage_" + modelData
                            text: ocrLanguageMenu.languages[modelData]
                            enabled: SpectacleCore.ocrStatus !== 1
                            onTriggered: SpectacleCore.startOcrExtraction(modelData)
                        }
                        onObjectAdded: (index, object) => ocrLanguageMenu.insertItem(index + 2, object)
                        onObjectRemoved: (index, object) => ocrLanguageMenu.removeItem(object)
                    }
                    GlassMenuSeparator {}
                    GlassMenuItem {
                        objectName: "nkshotScanCodeAction"
                        text: contextWindow.scanningCode ? i18nc("@info", "Reading code…") : i18nc("@action", "Read QR or barcode")
                        icon.name: "view-barcode-qr"
                        icon.color: palette.buttonText
                        enabled: !contextWindow.scanningCode
                        onTriggered: contextWindow.scanImageCode()
                    }
                    QQC.Label {
                        visible: !SpectacleCore.ocrAvailable
                        width: 224
                        height: visible ? implicitHeight : 0
                        padding: visible ? 10 : 0
                        text: i18nc("@info", "Local OCR is unavailable. Check that Tesseract and its language data are installed.")
                        wrapMode: Text.Wrap
                        color: Kos.AppTheme.mutedText
                    }
                }
            }
            Kos.LiquidActionButton {
                id: saveButton
                objectName: "nkshotSaveImage"
                toolbarAction: true
                iconOnly: true
                highlighted: true
                materialForm: true
                iconName: "checkmark"
                enabled: !floatingHeader.captureBusy && saveActionHost.action.enabled
                Accessible.name: saveActionHost.action.text
                Kos.KosToolTip { target: saveButton; text: saveButton.Accessible.name }
                onClicked: saveActionHost.action.trigger()
            }
            ViewerWindowControls {
                id: windowControls
                targetWindow: root.hostWindow
                actions: ["maximize", "minimize", "close"]
                maximizeMode: true
                circleSize: 13
                buttonWidth: 20
                buttonHeight: 22
                spacing: 6
                Layout.leftMargin: 4
                Layout.alignment: Qt.AlignVCenter
                LayoutMirroring.enabled: false
            }
        }
    }

    // Needed for scrolling via keyboard input
    Keys.priority: Keys.AfterItem
    Keys.enabled: !SpectacleCore.videoMode && contentLoader.item !== null
    Keys.forwardTo: contentLoader.item

    InlineMessageList {
        id: inlineMessageList
        // Notifications overlay the workbench below the floating top islands.
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: floatingHeader.height + 8
        anchors.rightMargin: 16
        width: Math.min(520, parent.width - 32)
        maximumHeight: Math.max(80, parent.height * 0.4)
        z: 3
    }

    // Auto-floating context pill for active tool stroke/fill/font/width options.
    Item {
        id: inlinePropertiesPill
        objectName: "nkshotInlinePropertiesPill"
        z: 2
        visible: root.editingImage && propertyContents.options !== AnnotationTool.NoOptions
        readonly property real horizontalPadding: 10
        readonly property real verticalPadding: 4
        width: Math.min(root.width - 24, propertyContents.implicitWidth + horizontalPadding * 2)
        height: propertyContents.implicitHeight + verticalPadding * 2
        x: root.boundedPosition((parent.width - width) / 2, width, parent.width)
        y: root.verticalTools
            ? Math.max(floatingHeader.height + 8, parent.height - height - root.overlayInset)
            : Math.max(floatingHeader.height + 8, annotationsToolBar.y - height - 8)
        onVisibleChanged: if (!visible) propertyContents.flushPendingChanges()

        Kos.LiquidPanelSurface {
            anchors.fill: parent
            backdrop: editorBackdrop
            cornerRadius: height / 2
            reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
            darkAppearance: Kos.AppTheme.dark
            shadowEnabled: false
        }

        AnnotationOptionsToolBarContents {
            id: propertyContents
            editorDocument: SpectacleCore.annotationDocument
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - inlinePropertiesPill.horizontalPadding * 2)
            verticalLayout: false
            displayMode: QQC.AbstractButton.IconOnly
        }
    }

    Kos.LiquidActionButtonGroup {
        id: annotationsToolBar
        objectName: "nkshotFloatingTools"
        z: 2
        materialForm: !Settings.useLiquidMaterial
        vertical: root.verticalTools
        showDividers: false
        backdrop: editorBackdrop
        x: root.verticalTools
            ? root.overlayInset
            : root.boundedPosition((parent.width - width) / 2, width, parent.width)
        y: root.verticalTools
            ? root.boundedPosition((parent.height - height) / 2, height, parent.height)
            : Math.max(floatingHeader.height + 8, parent.height - height - root.overlayInset)
        visible: root.editingImage

        readonly property int activeToolType: SpectacleCore.annotationDocument.tool.type
        readonly property bool extraToolSelected: activeToolType === AnnotationTool.HighlighterTool
            || activeToolType === AnnotationTool.LineTool
            || activeToolType === AnnotationTool.EllipseTool
            || activeToolType === AnnotationTool.NumberTool

        function selectTool(type) {
            SpectacleCore.annotationDocument.tool.type = activeToolType === type
                ? AnnotationTool.NoTool : type
        }

        icons: ["cursor_rays", "scribble", "arrow_up_right", "rectangle", "textformat", "drop", "square_grid_2x2", "crop", "ellipsis"]
        labels: [
            i18nc("@action:intoolbar", "Select"),
            i18nc("@action:intoolbar freehand tool", "Freehand"),
            i18nc("@action:intoolbar arrow tool", "Arrow"),
            i18nc("@action:intoolbar rectangle tool", "Rectangle"),
            i18nc("@action:intoolbar text tool", "Text"),
            i18nc("@action:intoolbar blur tool", "Blur"),
            i18nc("@action:intoolbar pixelate tool", "Pixelate"),
            i18nc("@action:intoolbar crop tool", "Crop"),
            i18nc("@action", "More tools")
        ]
        objectNames: [
            "nkshotToolSelect", "nkshotToolFreehand", "nkshotToolArrow", "nkshotToolRectangle",
            "nkshotToolText", "nkshotToolBlur", "nkshotToolPixelate", "nkshotToolCrop",
            "nkshotMoreToolsButton"
        ]
        enabledActions: [
            true, true, true, true, true, true, true,
            SpectacleCore.annotationDocument.canvasRect.width > 0,
            true
        ]
        checkedActions: [
            activeToolType === AnnotationTool.SelectTool,
            activeToolType === AnnotationTool.FreehandTool,
            activeToolType === AnnotationTool.ArrowTool,
            activeToolType === AnnotationTool.RectangleTool,
            activeToolType === AnnotationTool.TextTool,
            activeToolType === AnnotationTool.BlurTool,
            activeToolType === AnnotationTool.PixelateTool,
            activeToolType === AnnotationTool.CropTool,
            extraToolsMenu.visible || extraToolSelected
        ]
        onTriggered: index => {
            const tools = [
                AnnotationTool.SelectTool,
                AnnotationTool.FreehandTool,
                AnnotationTool.ArrowTool,
                AnnotationTool.RectangleTool,
                AnnotationTool.TextTool,
                AnnotationTool.BlurTool,
                AnnotationTool.PixelateTool,
                AnnotationTool.CropTool
            ]
            if (index < tools.length) {
                selectTool(tools[index])
            } else if (index === 8) {
                extraToolsMenu.open()
            }
        }

        GlassMenu {
            id: extraToolsMenu
            objectName: "nkshotExtraToolsMenu"
            anchorItem: annotationsToolBar
            preferredSide: root.verticalTools ? "right" : "top"
            alignRight: !root.verticalTools
            width: 220
            GlassMenuItem {
                objectName: "nkshotExtraPan"
                text: i18nc("@action", "Pan image")
                icon.name: "transform-browse"
                checkable: true
                checked: annotationsToolBar.activeToolType === AnnotationTool.NoTool
                onTriggered: SpectacleCore.annotationDocument.tool.type = AnnotationTool.NoTool
            }
            GlassMenuSeparator {}
            GlassMenuItem {
                objectName: "nkshotExtraHighlighter"
                text: i18nc("@action", "Highlighter")
                icon.name: "draw-highlight"
                checkable: true
                checked: annotationsToolBar.activeToolType === AnnotationTool.HighlighterTool
                onTriggered: SpectacleCore.annotationDocument.tool.type = AnnotationTool.HighlighterTool
            }
            GlassMenuItem {
                objectName: "nkshotExtraLine"
                text: i18nc("@action", "Line")
                icon.name: "draw-line"
                checkable: true
                checked: annotationsToolBar.activeToolType === AnnotationTool.LineTool
                onTriggered: SpectacleCore.annotationDocument.tool.type = AnnotationTool.LineTool
            }
            GlassMenuItem {
                objectName: "nkshotExtraEllipse"
                text: i18nc("@action", "Ellipse")
                icon.name: "draw-ellipse"
                checkable: true
                checked: annotationsToolBar.activeToolType === AnnotationTool.EllipseTool
                onTriggered: SpectacleCore.annotationDocument.tool.type = AnnotationTool.EllipseTool
            }
            GlassMenuItem {
                objectName: "nkshotExtraNumber"
                text: i18nc("@action", "Number")
                icon.name: "draw-number"
                checkable: true
                checked: annotationsToolBar.activeToolType === AnnotationTool.NumberTool
                onTriggered: SpectacleCore.annotationDocument.tool.type = AnnotationTool.NumberTool
            }
        }
    }

    // Edge-to-edge workbench scene sampled by ALL floating liquid glass surfaces.
    Item {
        id: workbenchScene
        objectName: "nkshotWorkbenchScene"
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            color: Kos.AppTheme.dark ? "#1C1C1E" : "#F2F2F5"
        }
        Image {
            id: ambientBackdropImage
            anchors.fill: parent
            source: contextWindow.ambientImageSource
            fillMode: Image.Stretch
            smooth: true
            cache: false
            asynchronous: false
            visible: Settings.useLiquidMaterial && !Kos.AppTheme.reduceTransparency
                && !SpectacleCore.videoMode && contextWindow.hasAmbientColors
            layer.enabled: visible && GraphicsInfo.api !== GraphicsInfo.Software
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1.0
                blurMax: 64
                autoPaddingEnabled: false
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: ambientBackdropImage.visible
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Kos.AppTheme.dark ? Qt.rgba(0.08, 0.08, 0.11, 0.50) : Qt.rgba(0.98, 0.98, 0.99, 0.40)
                }
                GradientStop {
                    position: 1.0
                    color: Kos.AppTheme.dark ? Qt.rgba(0.05, 0.05, 0.07, 0.62) : Qt.rgba(0.95, 0.95, 0.97, 0.50)
                }
            }
        }
        Loader {
            id: contentLoader
            objectName: "nkshotWorkbench"
            anchors.fill: parent
            sourceComponent: SpectacleCore.videoMode ? recordingViewComponent : screenshotViewComponent
            Component {
                id: recordingViewComponent
                RecordingView {}
            }
            Component {
                id: screenshotViewComponent
                ScreenshotView {
                    stageTopInset: floatingHeader.height + 8
                    stageBottomInset: 60
                    stageHorizontalInset: 60
                }
            }
        }
    }
    Kos.LiquidBackdrop {
        id: editorBackdrop
        objectName: "nkshotEditorBackdrop"
        sourceItem: workbenchScene
        registerAsDefault: false
        active: Settings.useLiquidMaterial && !Kos.AppTheme.reduceTransparency
            && GraphicsInfo.api !== GraphicsInfo.Software
        blur: 0.35
        maximumTextureSize: 2048
    }

    Component {
        id: zoomControlsComponent
        Kos.LiquidActionButton {
            id: zoomButton
            objectName: "nkshotZoomMenu"
            readonly property bool popupVisible: zoomMenu.visible
            materialForm: !Settings.useLiquidMaterial
            toolbarAction: true
            backdrop: editorBackdrop
            hasMenu: true
            enabled: !floatingHeader.captureBusy
            text: Math.round(contentLoader.item.currentZoom * 100) + "%"
            Accessible.name: i18nc("@action", "Image zoom") + " ("
                + Math.round(SpectacleCore.annotationDocument.canvasRect.width * SpectacleCore.annotationDocument.imageDpr) + " × "
                + Math.round(SpectacleCore.annotationDocument.canvasRect.height * SpectacleCore.annotationDocument.imageDpr) + ")"
            Accessible.role: Accessible.ButtonMenu
            Kos.KosToolTip { target: zoomButton; text: zoomButton.Accessible.name }
            onClicked: zoomMenu.open()
            GlassMenu {
                id: zoomMenu
                objectName: "nkshotZoomPopup"
                anchorItem: zoomButton
                preferredSide: "bottom"
                alignRight: false
                width: 176
                GlassMenuItem {
                    objectName: "nkshotFitImage"
                    text: i18nc("@action", "Fit to view")
                    onTriggered: contentLoader.item.fitToView()
                }
                GlassMenuItem {
                    text: "50%"
                    onTriggered: contentLoader.item.zoomToPercent(0.5)
                }
                GlassMenuItem {
                    text: "100%"
                    onTriggered: contentLoader.item.zoomToPercent(1.0)
                }
                GlassMenuItem {
                    text: "200%"
                    onTriggered: contentLoader.item.zoomToPercent(2.0)
                }
                GlassMenuSeparator {}
                GlassMenuItem {
                    objectName: "nkshotCompactZoomIn"
                    text: i18nc("@action", "Zoom in")
                    icon.name: "zoom-in"
                    enabled: contentLoader.item.currentZoom < contentLoader.item.maxZoom
                    onTriggered: contentLoader.item.zoomIn()
                }
                GlassMenuItem {
                    objectName: "nkshotCompactZoomOut"
                    text: i18nc("@action", "Zoom out")
                    icon.name: "zoom-out"
                    enabled: contentLoader.item.currentZoom > contentLoader.item.minZoom
                    onTriggered: contentLoader.item.zoomOut()
                }
            }
        }
    }

    BeautifyImagePopup {
        id: beautifyPopup
        sourceItem: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
        previewModel: contextWindow.presentationPreview
    }

    ImageCombinePopup {
        id: combinePopup
        sourceItem: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
        busy: contextWindow.combiningImages
        onChooseImages: (keepAllPixels, horizontal) => contextWindow.combineImages(keepAllPixels, horizontal)
    }

    ResizeImagePopup {
        id: resizePopup
        sourceItem: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
        onCreateCopy: (pixelWidth, quarterTurns, mirror) => contextWindow.resizeImageCopy(pixelWidth, quarterTurns, mirror)
    }

    ImageAdjustmentsPopup {
        id: adjustmentsPopup
        sourceItem: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
        previewModel: contextWindow.adjustmentPreview
        onAccepted: { if (contextWindow.createAdjustedCopy()) close() }
        onCancelled: close()
        onClosed: contextWindow.cancelAdjustments()
    }

    TextCoverPopup {
        id: textCoverPopup
        sourceItem: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
        session: contextWindow.textCoverSession
        onAccepted: { if (contextWindow.createCoveredCopy()) { submitted = true; close() } }
        onCancelled: close()
        onClosed: contextWindow.cancelTextCover()
    }

    ImageExportPopup {
        id: imageExportPopup
        sourceItem: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
        jpegAvailable: contextWindow.jpegAvailable
        webpAvailable: contextWindow.webpAvailable
        exportCallback: function(format, quality) {
            return contextWindow.exportImageAs(format, quality)
        }
    }

    Shortcut {
        enabled: contextWindow.annotating && !SpectacleCore.videoMode && contentLoader.item !== null
        sequences: [StandardKey.ZoomIn]
        onActivated: contentLoader.item.zoomIn()
    }
    Shortcut {
        enabled: contextWindow.annotating && !SpectacleCore.videoMode && contentLoader.item !== null
        sequences: [StandardKey.ZoomOut]
        onActivated: contentLoader.item.zoomOut()
    }
    // FIXME: This shortcut only exists here because spectacle interprets "Ctrl+Shift+,"
    // as "Ctrl+Shift+<" for some reason unless we use a QML Shortcut.
    Shortcut {
        sequences: [StandardKey.Preferences]
        onActivated: contextWindow.showPreferencesDialog()
    }

    RecentMediaPopup {
        id: recentPopup
        parent: QQC.Overlay.overlay
        sceneSource: workbenchScene
        reduceTransparency: !Settings.useLiquidMaterial || Kos.AppTheme.reduceTransparency
    }

    MediaDropTarget {
        id: mediaDrop
        anchors.fill: parent
        z: 100
        enabled: contextWindow.canDropMedia && !moreMenu.visible && !ocrLanguageMenu.visible && !(zoomLoader.item && zoomLoader.item.popupVisible)
            && !beautifyPopup.visible && !resizePopup.visible
            && !combinePopup.visible && !recentPopup.visible
            && !adjustmentsPopup.visible && !textCoverPopup.visible && !imageExportPopup.visible
        canAcceptCallback: urls => contextWindow.canAcceptMediaDrop(urls)
        openCallback: urls => contextWindow.openDroppedMedia(urls)
        Connections {
            target: SpectacleCore
            function onCurrentVideoChanged() { mediaDrop.clear() }
            function onVideoModeChanged() { mediaDrop.clear() }
        }
        Connections {
            target: SpectacleCore.annotationDocument
            function onRepaintNeeded(types) { mediaDrop.clear() }
        }
    }

}

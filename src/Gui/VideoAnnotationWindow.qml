// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.spectacle.private
import org.kde.kquickimageeditor

QQC.Pane {
    id: root
    padding: 12
    readonly property real canvasRadius: 14
    readonly property real canvasInset: canvasRadius
    property real zoom: 0
    readonly property var document: annotationWindow.document
    readonly property real fitZoom: document.canvasRect.width > 0 && document.canvasRect.height > 0
        && canvas.width > 2 * canvasInset && canvas.height > 2 * canvasInset
        ? Math.min(1, (canvas.width - 2 * canvasInset) / document.canvasRect.width,
                        (canvas.height - 2 * canvasInset) / document.canvasRect.height) : 1
    readonly property real viewZoom: zoom > 0 ? zoom : fitZoom
    palette.text: Kos.AppTheme.paletteText
    palette.buttonText: Kos.AppTheme.paletteText
    palette.windowText: Kos.AppTheme.paletteText
    background: Rectangle { color: Kos.AppTheme.contentSecondaryBackground }

    function commitOptions() {
        root.forceActiveFocus()
        options.flushPendingChanges()
    }

    component ActionButton: Kos.LiquidActionButton {
        property bool primary: false
        materialForm: true
        implicitHeight: 30
        implicitWidth: iconOnly ? implicitHeight : Math.max(implicitHeight, implicitContentWidth + leftPadding + rightPadding)
        highlighted: primary
        font.pixelSize: Kos.AppTheme.compactControlFontSize
        reduceMotion: Settings.reduceUiMotion
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            QQC.Label {
                visible: root.width >= 480
                text: i18nc("@title", "Video annotations")
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: Kos.AppTheme.paletteText
            }
            Item { Layout.fillWidth: true }
            UndoRedoGroup {
                editorDocument: root.document
                buttonHeight: 30
                animationsEnabled: false
            }
            ActionButton {
                objectName: "nkshotCopyEditorDone"
                primary: true
                text: i18nc("@action", "Done")
                onClicked: {
                    root.commitOptions()
                    annotationWindow.commitAnnotations()
                }
            }
        }

        QQC.Label {
            id: feedback
            Layout.fillWidth: true
            text: i18nc("@info", "Fixed marks for this export. Done or closing keeps them editable here; the original stays unchanged.")
            color: Kos.AppTheme.mutedText
            wrapMode: Text.Wrap
            Connections {
                target: annotationWindow
                function onStatusMessage(message) {
                    feedback.text = message
                }
            }
        }

        Rectangle {
            id: canvas
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Kos.AppTheme.contentBackground
            radius: root.canvasRadius
            clip: true

            Flickable {
                id: view
                objectName: "nkshotCopyEditorViewport"
                anchors.fill: parent
                contentWidth: Math.max(width, editor.width * root.viewZoom + 2 * root.canvasInset)
                contentHeight: Math.max(height, editor.height * root.viewZoom + 2 * root.canvasInset)
                interactive: root.document.tool.type === AnnotationTool.NoTool
                boundsBehavior: Flickable.StopAtBounds
                QQC.ScrollBar.vertical: QQC.ScrollBar { }
                QQC.ScrollBar.horizontal: QQC.ScrollBar { }

                AnnotationEditor {
                    id: editor
                    editorDocument: root.document
                    width: root.document.canvasRect.width
                    height: root.document.canvasRect.height
                    x: Math.max(root.canvasInset, (view.contentWidth - width * scale) / 2)
                    y: Math.max(root.canvasInset, (view.contentHeight - height * scale) / 2)
                    scale: root.viewZoom
                    transformOrigin: Item.TopLeft
                }
            }

            ImageViewportNavigation {
                id: navigation
                objectName: "nkshotCopyEditorNavigation"
                anchors.fill: parent
                viewport: view
                imageItem: editor
                zoom: root.viewZoom
                fitZoom: root.fitZoom
                fitMode: root.zoom <= 0
                onZoomRequested: value => root.zoom = value
                onFitRequested: root.zoom = 0
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6
            ActionButton {
                objectName: "nkshotCopyEditorFit"
                text: i18nc("@action", "Fit")
                QQC.ToolTip.visible: hovered
                QQC.ToolTip.text: i18nc("@info", "Fit canvas (Ctrl+0)")
                onClicked: navigation.fit()
            }
            ActionButton {
                objectName: "nkshotCopyEditorZoomOut"
                text: "−"
                Accessible.name: i18nc("@action", "Zoom out")
                onClicked: navigation.step(1 / 1.25)
            }
            ActionButton {
                objectName: "nkshotCopyEditorActualSize"
                Layout.preferredWidth: 62
                leftPadding: 4
                rightPadding: 4
                text: (root.viewZoom < 0.01 ? (root.viewZoom * 100).toPrecision(2) : Math.round(root.viewZoom * 100)) + "%"
                Accessible.name: i18nc("@action", "Reset zoom to 100 percent")
                QQC.ToolTip.visible: hovered
                QQC.ToolTip.text: i18nc("@info", "Reset zoom to 100% (Ctrl+1). Ctrl+wheel zooms; middle-drag pans.")
                onClicked: navigation.zoomTo(1)
            }
            ActionButton {
                objectName: "nkshotCopyEditorZoomIn"
                iconOnly: true
                iconName: "plus"
                Accessible.name: i18nc("@action", "Zoom in")
                onClicked: navigation.step(1.25)
            }
        }

        AnnotationOptionsToolBarContents {
            id: options
            editorDocument: root.document
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.availableWidth
            displayMode: QQC.AbstractButton.IconOnly
        }

        AnnotationsToolBarContents {
            editorDocument: root.document
            annotationOnly: true
            essentialsOnly: true
            displayMode: QQC.AbstractButton.IconOnly
            paletteMode: true
            showUndoRedo: false
            showNoneButton: true
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.availableWidth
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            root.commitOptions()
            annotationWindow.commitAnnotations()
        }
    }
}

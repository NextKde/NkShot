/*
 * SPDX-FileCopyrightText: 2022 Noah Davis <noahadvs@gmail.com>
 * SPDX-License-Identifier: LGPL-2.0-or-later
 */

import QtQuick
import QtQuick.Controls as QQC
import Kos.Ui as Kos
import org.kde.kirigami as Kirigami
import org.kde.spectacle.private
import org.kde.kquickimageeditor

// Can't use ScrollView because ScrollView prevents mice from being able to drag the view
EmptyPage {
    id: root

    objectName: "nkshotScreenshotView"
    property real stageTopInset: 0
    property real stageBottomInset: 0
    property real stageHorizontalInset: 0
    readonly property real fitWidth: Math.max(1, flickable.width - stageHorizontalInset * 2)
    readonly property real fitHeight: Math.max(1, flickable.height - stageTopInset - stageBottomInset)
    readonly property real fitZoom: Math.min(fitWidth / Math.max(1, SpectacleCore.annotationDocument.canvasRect.width),
                                             fitHeight / Math.max(1, SpectacleCore.annotationDocument.canvasRect.height))
    // Match the window fit: allow high-DPI captures to use their source pixels,
    // but do not magnify tiny images just to fill the minimum window size.
    readonly property real automaticZoom: Math.min(Math.max(1, SpectacleCore.annotationDocument.imageDpr), fitZoom)
    readonly property real minZoom: Math.min(fitZoom, 1)
    readonly property real maxZoom: Math.max(minZoom, 8)
    readonly property real currentZoom: annotationEditor.scale
    readonly property bool imageOverflows: flickable.contentWidth > flickable.width
        || flickable.contentHeight > flickable.height
    property bool automaticFit: true
    property real requestedZoom: 1
    readonly property rect visibleImageRect: {
        const left = Math.max(0, annotationEditor.x - flickable.contentX)
        const top = Math.max(0, annotationEditor.y - flickable.contentY)
        const right = Math.min(flickable.width, annotationEditor.x - flickable.contentX + annotationEditor.width * currentZoom)
        const bottom = Math.min(flickable.height, annotationEditor.y - flickable.contentY + annotationEditor.height * currentZoom)
        return Qt.rect(left, top, Math.max(0, right - left), Math.max(0, bottom - top))
    }

    function fitToView() {
        automaticFit = true
        flickable.contentX = 0
        flickable.contentY = 0
        flickable.returnToBounds()
    }

    function zoomToPercent(percent, center = flickable.mapToItem(flickable.contentItem,
                                                                 flickable.width / 2,
                                                                 flickable.height / 2)) {
        const oldW = SpectacleCore.annotationDocument.canvasRect.width * annotationEditor.scale
        const oldH = SpectacleCore.annotationDocument.canvasRect.height * annotationEditor.scale
        requestedZoom = Math.max(root.minZoom, Math.min(percent, root.maxZoom))
        automaticFit = false
        const w = SpectacleCore.annotationDocument.canvasRect.width * annotationEditor.scale
        const h = SpectacleCore.annotationDocument.canvasRect.height * annotationEditor.scale

        if (center.x !== 0) {
            const min = flickable.width - Math.max(w, flickable.contentItem.width)
            const target = dprRound(flickable.contentItem.x + center.x + (-center.x * w / oldW))
            flickable.contentX = -Math.max(min, Math.min(target, 0)) // max
        }
        if (center.y !== 0) {
            const min = flickable.height - Math.max(h, flickable.contentItem.height)
            const target = dprRound(flickable.contentItem.y + center.y + (-center.y * w / oldW))
            flickable.contentY = -Math.max(min, Math.min(target, 0)) // max
        }
        flickable.returnToBounds()
    }

    function zoomIn(centerPos = flickable.mapToItem(flickable.contentItem,
                                                    flickable.width / 2,
                                                    flickable.height / 2)) {
        let stepSize = 1
        if (currentZoom < 1) {
            stepSize = 0.25
        } else if (currentZoom < 2) {
            stepSize = 0.5
        }
        zoomToPercent(currentZoom - (currentZoom % stepSize) + stepSize, centerPos)
    }

    function zoomOut(centerPos = flickable.mapToItem(flickable.contentItem,
                                                     flickable.width / 2,
                                                     flickable.height / 2)) {
        let inverseRemainder = 1 - (currentZoom % 1)
        let stepSize = 1
        if (currentZoom <= 1) {
            stepSize = 0.25
        } else if (currentZoom <= 2) {
            stepSize = 0.5
        }
        zoomToPercent(currentZoom + (inverseRemainder % stepSize) - stepSize, centerPos)
    }

    // Overlay scrollbars must not resize the viewport: their visibility depends
    // on content size, which itself depends on the viewport through fitZoom.
    padding: 0

    contentItem: Flickable {
        id: flickable

        clip: true
        interactive: !contextWindow.annotating
            || SpectacleCore.annotationDocument.tool.type === AnnotationTool.NoTool
        boundsBehavior: Flickable.StopAtBounds
        rebound: Transition {} // Instant transition. Null doesn't do this.
        contentWidth: Math.max(width, SpectacleCore.annotationDocument.canvasRect.width * annotationEditor.scale)
        contentHeight: Math.max(height, SpectacleCore.annotationDocument.canvasRect.height * annotationEditor.scale)

        Kirigami.WheelHandler {
            property point angleDelta: Qt.point(0,0)
            Binding on angleDelta { // reset when annotation tools are hidden
                value: Qt.point(0,0)
                when: !contextWindow.annotating
                restoreMode: Binding.RestoreNone
            }
            target: flickable
            keyNavigationEnabled: true
            scrollFlickableTarget: true
            horizontalStepSize: dprRound(Application.styleHints.wheelScrollLines * 20)
            verticalStepSize: dprRound(Application.styleHints.wheelScrollLines * 20)
            onWheel: wheel => {
                    if (wheel.modifiers & Qt.ControlModifier && scrollFlickableTarget) {
                    // apparently it's impossible to add points to each other directly in QML
                    angleDelta.x += wheel.angleDelta.x
                    angleDelta.y += wheel.angleDelta.y
                    if (angleDelta.x >= 120 || angleDelta.y >= 120) {
                        angleDelta = Qt.point(0,0)
                        const centerPos = flickable.mapToItem(flickable.contentItem, wheel.x, wheel.y)
                        root.zoomIn(centerPos)
                    } else if (angleDelta.x <= -120 || angleDelta.y <= -120) {
                        angleDelta = Qt.point(0,0)
                        const centerPos = flickable.mapToItem(flickable.contentItem, wheel.x, wheel.y)
                        root.zoomOut(centerPos)
                    }
                    wheel.accepted = true
                }
            }
        }

        PinchHandler {
            id: pinchHandler
            acceptedButtons: Qt.LeftButton
            target: null
            // No 2 finger drag because it's difficult to make without the
            // viewport moving in janky ways. The viewport still moves in janky
            // ways near edges, but it's not as bad as with 2 finger drag.
            onScaleChanged: (delta) => {
                root.zoomToPercent(root.currentZoom * delta)
            }
        }

        QQC.ScrollBar.vertical: QQC.ScrollBar {
            id: verticalScrollBar
            parent: root
            z: 1
            anchors.right: parent.right
            y: root.topPadding
            height: root.availableHeight
            active: horizontalScrollBar.active
        }
        QQC.ScrollBar.horizontal: QQC.ScrollBar {
            id: horizontalScrollBar
            parent: root
            z: 1
            x: root.leftPadding
            anchors.bottom: parent.bottom
            width: root.availableWidth
            active: verticalScrollBar.active
        }

        MouseArea {
            z: -1
            anchors.fill: annotationEditor
            transformOrigin: annotationEditor.transformOrigin
            scale: annotationEditor.scale
            enabled: !contextWindow.annotating
                || (flickable.interactive
                    && (flickable.contentItem.width > flickable.width
                        || flickable.contentItem.height > flickable.height))
            cursorShape: enabled ?
                (containsPress || flickable.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                : undefined
            onPositionChanged: if (!contextWindow.annotating && !root.imageOverflows) {
                contextWindow.startDrag()
            }
        }

        Kos.LiquidOuterShadow {
            z: -2
            x: annotationEditor.x
            y: annotationEditor.y
            width: annotationEditor.width * annotationEditor.scale
            height: annotationEditor.height * annotationEditor.scale
            visible: annotationEditor.visible && width > 0 && height > 0
            radius: 4
            shadowOpacity: Kos.AppTheme.dark ? 0.45 : 0.16
            softness: 14
            spread: 22
            offset: Qt.vector2d(0, 6)
        }

        AnnotationEditor {
            id: annotationEditor
            objectName: "nkshotImageCanvas"
            x: dprRound((flickable.contentItem.width - SpectacleCore.annotationDocument.canvasRect.width * scale) / 2)
            y: {
                const scaledH = SpectacleCore.annotationDocument.canvasRect.height * scale
                if (scaledH <= root.fitHeight && flickable.contentItem.height <= flickable.height) {
                    return dprRound(root.stageTopInset + (root.fitHeight - scaledH) / 2)
                }
                return dprRound((flickable.contentItem.height - scaledH) / 2)
            }
            implicitWidth: SpectacleCore.annotationDocument.canvasRect.width
            implicitHeight: SpectacleCore.annotationDocument.canvasRect.height
            transformOrigin: Item.TopLeft
            scale: root.automaticFit ? root.automaticZoom : Math.max(root.minZoom, Math.min(root.requestedZoom, root.maxZoom))
            visible: true
            enabled: contextWindow.annotating
            editorDocument: SpectacleCore.annotationDocument
            Keys.forwardTo: cropTool
            Keys.priority: Keys.AfterItem
        }

        Rectangle {
            z: 1
            x: annotationEditor.x
            y: annotationEditor.y
            width: annotationEditor.width * annotationEditor.scale
            height: annotationEditor.height * annotationEditor.scale
            visible: annotationEditor.visible && width > 0 && height > 0
            color: "transparent"
            border.width: 1
            border.color: Kos.AppTheme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
        }

        CropTool {
            id: cropTool
            anchors.fill: annotationEditor
            transformOrigin: annotationEditor.transformOrigin
            scale: annotationEditor.scale
            viewport: annotationEditor
            active: contextWindow.annotating
                && SpectacleCore.annotationDocument.tool.type === AnnotationTool.CropTool
        }

        AnimatedLoader {
            parent: flickable
            anchors.centerIn: parent
            state: cropTool.item && !cropTool.item.activeFocus && cropTool.item.opacity === 0 ? "active" : "inactive"
            sourceComponent: Kirigami.Heading {
                id: cropToolHelp
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: i18nc("@info crop tool explanation", "Click and drag to make a selection.\nDouble click the selection to accept and crop.\nRight click to clear the selection.")
                padding: cropToolHelpMetrics.height - cropToolHelpMetrics.descent
                leftPadding: cropToolHelpMetrics.height
                rightPadding: cropToolHelpMetrics.height
                background: FloatingBackground {
                    color: Qt.rgba(palette.window.r, palette.window.g, palette.window.b, 0.9)
                    radius: cropToolHelpMetrics.height
                }
                FontMetrics {
                    id: cropToolHelpMetrics
                    font: cropToolHelp.font
                }
            }
        }
    }

    Connections {
        target: SpectacleCore.annotationDocument
        function onCanvasRectChanged() { root.fitToView() }
    }
}

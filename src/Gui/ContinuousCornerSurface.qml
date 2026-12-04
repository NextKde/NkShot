// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    property real radius: 14
    property color color: "white"
    // Zero fills the squircle contour. Positive thickness strokes a crisp inset border.
    property real borderWidth: 0

    preferredRendererType: Shape.CurveRenderer
    antialiasing: true

    function squirclePath(inset) {
        const l = inset
        const t = inset
        const r = width - inset
        const b = height - inset
        const w = r - l
        const h = b - t
        if (w <= 0 || h <= 0)
            return ""

        const s = Math.max(0, Math.min(radius * 1.25, w / 2, h / 2))
        if (s <= 0)
            return `M ${l} ${t} H ${r} V ${b} H ${l} Z`

        const c = s * 0.35
        return `M ${l + s} ${t}`
            + ` L ${r - s} ${t} C ${r - c} ${t} ${r} ${t + c} ${r} ${t + s}`
            + ` L ${r} ${b - s} C ${r} ${b - c} ${r - c} ${b} ${r - s} ${b}`
            + ` L ${l + s} ${b} C ${l + c} ${b} ${l} ${b - c} ${l} ${b - s}`
            + ` L ${l} ${t + s} C ${l} ${t + c} ${l + c} ${t} ${l + s} ${t} Z`
    }

    ShapePath {
        fillColor: root.borderWidth > 0 ? "transparent" : root.color
        strokeColor: root.borderWidth > 0 ? root.color : "transparent"
        strokeWidth: root.borderWidth > 0 ? root.borderWidth : -1
        PathSvg { path: root.squirclePath(root.borderWidth > 0 ? root.borderWidth / 2 : 0) }
    }
}

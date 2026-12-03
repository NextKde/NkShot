// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    property real radius: 36
    readonly property real effectiveRadius: Math.max(0, Math.min(radius, width / 2, height / 2))
    property color color: "white"
    // Zero fills the contour. A positive thickness draws an inset border.
    property real borderWidth: 0

    preferredRendererType: Shape.CurveRenderer
    antialiasing: true

    function contour(inset) {
        const left = inset
        const top = inset
        const right = width - inset
        const bottom = height - inset
        if (right <= left || bottom <= top)
            return ""

        const r = effectiveRadius
        if (r <= 2 * inset)
            return `M ${left} ${top} H ${right} V ${bottom} H ${left} Z`

        // A cubic superellipse meets each straight edge with zero curvature.
        // Offset along its normal so the border stays equally thick at the corner.
        const corners = [[width - r, r, 0, -1], [width - r, height - r, 1, 0],
                         [r, height - r, 0, 1], [r, r, -1, 0]]
        let path = `M ${r} ${top}`
        for (const [cx, cy, ux, uy] of corners) {
            path += ` L ${cx + (r - inset) * ux} ${cy + (r - inset) * uy}`
            const steps = 40
            for (let i = 1; i <= steps; ++i) {
                const angle = Math.PI * i / (2 * steps)
                const u = i === steps ? 0 : Math.pow(Math.cos(angle), 2 / 3)
                const v = Math.pow(Math.sin(angle), 2 / 3)
                const normal = Math.hypot(u * u, v * v)
                const x = r * u - inset * u * u / normal
                const y = r * v - inset * v * v / normal
                path += ` L ${cx + x * ux - y * uy} ${cy + x * uy + y * ux}`
            }
        }
        return path + " Z"
    }

    ShapePath {
        fillRule: ShapePath.OddEvenFill
        fillColor: root.color
        strokeWidth: -1
        PathSvg { path: root.contour(0) + (root.borderWidth > 0 ? root.contour(root.borderWidth) : "") }
    }
}

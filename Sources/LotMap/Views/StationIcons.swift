import SwiftUI

/// Exact crisp vector icon paths for all 10 stations, ported 1:1 from `lot-map/hooks/setup.ts`.
/// Centered around `(0, 0)` within roughly `[-9, 9]` logical units.
public enum StationIcons {
    public static func path(for station: StationId) -> Path {
        var p = Path()
        switch station {
        case .you:
            // Head ring (0, -3.6, r: 3.4)
            p.addEllipse(in: CGRect(x: -3.4, y: -3.6 - 3.4, width: 6.8, height: 6.8))
            // Shoulders: M-6.5 8 c0 -4 3 -6.2 6.5 -6.2 s6.5 2.2 6.5 6.2
            p.move(to: CGPoint(x: -6.5, y: 8))
            p.addCurve(
                to: CGPoint(x: 0, y: 1.8),
                control1: CGPoint(x: -6.5, y: 4.0),
                control2: CGPoint(x: -3.5, y: 1.8)
            )
            p.addCurve(
                to: CGPoint(x: 6.5, y: 8),
                control1: CGPoint(x: 3.5, y: 1.8),
                control2: CGPoint(x: 6.5, y: 4.0)
            )

        case .model:
            // Chip body (-5, -5, 10, 10)
            p.addRect(CGRect(x: -5, y: -5, width: 10, height: 10))
            // Top & bottom pins
            for x in [-2.0, 2.0] {
                p.move(to: CGPoint(x: x, y: -8.5))
                p.addLine(to: CGPoint(x: x, y: -5))
                p.move(to: CGPoint(x: x, y: 5))
                p.addLine(to: CGPoint(x: x, y: 8.5))
            }
            // Left & right pins
            for y in [-2.0, 2.0] {
                p.move(to: CGPoint(x: -8.5, y: y))
                p.addLine(to: CGPoint(x: -5, y: y))
                p.move(to: CGPoint(x: 5, y: y))
                p.addLine(to: CGPoint(x: 8.5, y: y))
            }

        case .memory:
            // 3-node graph triangle with vertex circles clipped cleanly outside node centers
            let v1 = CGPoint(x: -5, y: 4.5)
            let v2 = CGPoint(x: 0, y: -5)
            let v3 = CGPoint(x: 6, y: 3.5)
            let r: CGFloat = 2.1
            addTrimmedSegment(&p, from: v1, to: v2, trim: r)
            addTrimmedSegment(&p, from: v2, to: v3, trim: r)
            addTrimmedSegment(&p, from: v1, to: v3, trim: r)
            for v in [v1, v2, v3] {
                p.addEllipse(in: CGRect(x: v.x - r, y: v.y - r, width: r * 2, height: r * 2))
            }

        case .files:
            // Document with folded corner: M-5.5 -8 h7.5 l3.5 3.5 v12.5 h-11 z M2 -8 v3.5 h3.5
            p.move(to: CGPoint(x: -5.5, y: -8))
            p.addLine(to: CGPoint(x: 2, y: -8))
            p.addLine(to: CGPoint(x: 5.5, y: -4.5))
            p.addLine(to: CGPoint(x: 5.5, y: 8))
            p.addLine(to: CGPoint(x: -5.5, y: 8))
            p.closeSubpath()
            p.move(to: CGPoint(x: 2, y: -8))
            p.addLine(to: CGPoint(x: 2, y: -4.5))
            p.addLine(to: CGPoint(x: 5.5, y: -4.5))

        case .shell:
            // Terminal prompt >_
            p.move(to: CGPoint(x: -7.5, y: -5))
            p.addLine(to: CGPoint(x: -2.5, y: 0))
            p.addLine(to: CGPoint(x: -7.5, y: 5))
            p.move(to: CGPoint(x: 0, y: 6))
            p.addLine(to: CGPoint(x: 7.5, y: 6))

        case .web:
            // Globe (0, 0, r: 7.8) + equator + 2 curved meridians
            p.addEllipse(in: CGRect(x: -7.8, y: -7.8, width: 15.6, height: 15.6))
            p.move(to: CGPoint(x: -7.8, y: 0))
            p.addLine(to: CGPoint(x: 7.8, y: 0))
            p.move(to: CGPoint(x: 0, y: -7.8))
            p.addCurve(
                to: CGPoint(x: 0, y: 7.8),
                control1: CGPoint(x: -4.2, y: -3.6),
                control2: CGPoint(x: -4.2, y: 3.6)
            )
            p.move(to: CGPoint(x: 0, y: -7.8))
            p.addCurve(
                to: CGPoint(x: 0, y: 7.8),
                control1: CGPoint(x: 4.2, y: -3.6),
                control2: CGPoint(x: 4.2, y: 3.6)
            )

        case .browser:
            // Window rectangle + title bar + 2 control dots
            p.addRect(CGRect(x: -8.5, y: -6.5, width: 17, height: 13))
            p.move(to: CGPoint(x: -8.5, y: -2.8))
            p.addLine(to: CGPoint(x: 8.5, y: -2.8))
            p.move(to: CGPoint(x: -6.3, y: -4.7))
            p.addLine(to: CGPoint(x: -6.1, y: -4.7))
            p.move(to: CGPoint(x: -3.8, y: -4.7))
            p.addLine(to: CGPoint(x: -3.6, y: -4.7))

        case .agents:
            // Branching constellation with 3 ringed nodes
            let top = CGPoint(x: 0, y: -6)
            let left = CGPoint(x: -6.5, y: 5.5)
            let right = CGPoint(x: 6.5, y: 5.5)
            let hub = CGPoint(x: 0, y: -0.5)
            let r: CGFloat = 2.1
            addTrimmedSegment(&p, from: top, to: hub, trimStart: r, trimEnd: 0)
            addTrimmedSegment(&p, from: hub, to: left, trimStart: 0, trimEnd: r)
            addTrimmedSegment(&p, from: hub, to: right, trimStart: 0, trimEnd: r)
            for node in [top, left, right] {
                p.addEllipse(in: CGRect(x: node.x - r, y: node.y - r, width: r * 2, height: r * 2))
            }

        case .skills:
            // Lightning bolt: M1.5 -8.5 L-5.5 1 h4.5 l-1.5 7.5 l7.5 -9.8 h-4.5 z
            p.move(to: CGPoint(x: 1.5, y: -8.5))
            p.addLine(to: CGPoint(x: -5.5, y: 1.0))
            p.addLine(to: CGPoint(x: -1.0, y: 1.0))
            p.addLine(to: CGPoint(x: -2.5, y: 8.5))
            p.addLine(to: CGPoint(x: 5.0, y: -1.3))
            p.addLine(to: CGPoint(x: 0.5, y: -1.3))
            p.closeSubpath()

        case .hooks:
            // Hook stem + semicircular U-hook + top eyelet ring
            p.move(to: CGPoint(x: 2.5, y: -5.5))
            p.addLine(to: CGPoint(x: 2.5, y: 2.5))
            // Arc from (2.5, 2.5) clockwise through bottom to (-5.9, 2.5) -> center (-1.7, 2.5), r = 4.2
            p.addArc(
                center: CGPoint(x: -1.7, y: 2.5),
                radius: 4.2,
                startAngle: .degrees(0),
                endAngle: .degrees(180),
                clockwise: false
            )
            p.addLine(to: CGPoint(x: -5.9, y: 1.0))
            p.addEllipse(in: CGRect(x: 2.5 - 1.8, y: -7.3 - 1.8, width: 3.6, height: 3.6))
        }
        return p
    }

    private static func addTrimmedSegment(
        _ p: inout Path,
        from a: CGPoint,
        to b: CGPoint,
        trim: CGFloat
    ) {
        addTrimmedSegment(&p, from: a, to: b, trimStart: trim, trimEnd: trim)
    }

    private static func addTrimmedSegment(
        _ p: inout Path,
        from a: CGPoint,
        to b: CGPoint,
        trimStart: CGFloat,
        trimEnd: CGFloat
    ) {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let d = hypot(dx, dy)
        guard d > trimStart + trimEnd else { return }
        let ux = dx / d
        let uy = dy / d
        p.move(to: CGPoint(x: a.x + ux * trimStart, y: a.y + uy * trimStart))
        p.addLine(to: CGPoint(x: b.x - ux * trimEnd, y: b.y - uy * trimEnd))
    }
}

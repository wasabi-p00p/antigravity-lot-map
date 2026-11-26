import SwiftUI
import AppKit

/// Hardware-accelerated 60–120fps native SwiftUI Canvas implementing the exact visual language of `lot-map`:
/// elliptical 10-station ring, worn spokes, curved quadratic route trails, comet-tailed pulses,
/// parallel lanes, dual clock hands, orbiting subagent crew, breathing core, context window ring,
/// model-switch resonance rings, and answer-ready wave.
public struct LotMapCanvas: View {
    public let board: BoardState
    public let setup: MapSetup
    public let palette: LotPalette
    @Binding public var selectedStation: StationId?
    @Binding public var hoveredStation: StationId?
    public var frozenNow: TimeInterval?

    // Exact logical geometry from `lot-map/hooks/draw.ts`
    public static let logicalW: CGFloat = 460
    public static let logicalH: CGFloat = 430
    private static let cx: CGFloat = 230
    private static let cy: CGFloat = 212
    private static let rx: CGFloat = 176
    private static let ry: CGFloat = 164
    private static let nodeR: CGFloat = 22
    private static let coreR: CGFloat = 40
    private static let hubR: CGFloat = 48
    private static let bendFactors: [CGFloat] = [0.5, 0.5, 0.4, 0.45, 0.55, 0.75]

    public init(
        board: BoardState,
        setup: MapSetup,
        palette: LotPalette,
        selectedStation: Binding<StationId?>,
        hoveredStation: Binding<StationId?>,
        frozenNow: TimeInterval? = nil
    ) {
        self.board = board
        self.setup = setup
        self.palette = palette
        self._selectedStation = selectedStation
        self._hoveredStation = hoveredStation
        self.frozenNow = frozenNow
    }

    public var body: some View {
        TimelineView(.animation(paused: frozenNow != nil)) { timeline in
            let now = frozenNow ?? timeline.date.timeIntervalSince1970
            GeometryReader { geo in
                let transform = canvasTransform(in: geo.size)
                Canvas(opaque: false, colorMode: .linear, rendersAsynchronously: false) { ctx, size in
                    drawScene(ctx: &ctx, size: size, now: now)
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        hoveredStation = hitTestStation(at: loc, transform: transform)
                    case .ended:
                        hoveredStation = nil
                    }
                }
                .onTapGesture { location in
                    if let hit = hitTestStation(at: location, transform: transform) {
                        withAnimation(.easeOut(duration: 0.16)) {
                            selectedStation = (selectedStation == hit) ? nil : hit
                        }
                    } else if selectedStation != nil {
                        withAnimation(.easeOut(duration: 0.16)) {
                            selectedStation = nil
                        }
                    }
                }
                .onHover { hovering in
                    if !hovering {
                        NSCursor.arrow.set()
                    }
                }
                .onChange(of: hoveredStation) { _, newValue in
                    if newValue != nil {
                        NSCursor.pointingHand.set()
                    } else {
                        NSCursor.arrow.set()
                    }
                }
            }
        }
        .aspectRatio(Self.logicalW / Self.logicalH, contentMode: .fit)
    }

    // MARK: - Coordinate Math

    private struct CanvasTransform {
        let scale: CGFloat
        let offsetX: CGFloat
        let offsetY: CGFloat

        func toLogical(_ pt: CGPoint) -> CGPoint {
            CGPoint(x: (pt.x - offsetX) / scale, y: (pt.y - offsetY) / scale)
        }
    }

    private func canvasTransform(in size: CGSize) -> CanvasTransform {
        let scale = min(size.width / Self.logicalW, size.height / Self.logicalH)
        let offsetX = (size.width - Self.logicalW * scale) * 0.5
        let offsetY = (size.height - Self.logicalH * scale) * 0.5
        return CanvasTransform(scale: max(scale, 0.01), offsetX: offsetX, offsetY: offsetY)
    }

    private var ringShift: Int {
        setup.layout == .youBottom ? StationId.allCases.count / 2 : 0
    }

    private func angle(for index: Double) -> Double {
        ((index + Double(ringShift)) * 2.0 * .pi) / Double(StationId.allCases.count)
    }

    private func pointAt(angle a: Double, factor f: CGFloat = 1.0) -> CGPoint {
        CGPoint(
            x: Self.cx + Self.rx * f * CGFloat(sin(a)),
            y: Self.cy - Self.ry * f * CGFloat(cos(a))
        )
    }

    private func stationPoint(_ station: StationId) -> CGPoint {
        pointAt(angle: angle(for: Double(station.ringIndex)))
    }

    private func edgePoint(from a: CGPoint, toward b: CGPoint, radius r: CGFloat) -> CGPoint {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let d = max(hypot(dx, dy), 0.001)
        return CGPoint(x: a.x + (dx * r) / d, y: a.y + (dy * r) / d)
    }

    private func aside(_ a: CGPoint, _ b: CGPoint, offset: CGFloat) -> (CGPoint, CGPoint) {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let d = max(hypot(dx, dy), 0.001)
        let nx = (-dy * offset) / d
        let ny = (dx * offset) / d
        return (CGPoint(x: a.x + nx, y: a.y + ny), CGPoint(x: b.x + nx, y: b.y + ny))
    }

    private func hitTestStation(at location: CGPoint, transform: CanvasTransform) -> StationId? {
        let logical = transform.toLogical(location)
        var best: (StationId, CGFloat)?
        for station in StationId.allCases {
            let p = stationPoint(station)
            let dist = hypot(logical.x - p.x, logical.y - p.y)
            if dist <= Self.nodeR + 14 {
                if best == nil || dist < best!.1 {
                    best = (station, dist)
                }
            }
        }
        return best?.0
    }

    // MARK: - Master Render Pass

    private func drawScene(ctx: inout GraphicsContext, size: CGSize, now: TimeInterval) {
        let t = canvasTransform(in: size)
        ctx.translateBy(x: t.offsetX, y: t.offsetY)
        ctx.scaleBy(x: t.scale, y: t.scale)

        let c = palette
        let isStill = setup.motion == .reduced
        let core = CGPoint(x: Self.cx, y: Self.cy)
        let agentsAt = stationPoint(.agents)
        let recent = BoardEngine.shownOf(board.entries)
        let anyRunning = recent.contains { $0.status == .run }

        // 1. Subtle concentric dashed radar contours
        for (erx, ery) in [(66.0, 62.0), (104.0, 97.0), (142.0, 132.0)] {
            let rect = CGRect(x: Self.cx - erx, y: Self.cy - ery, width: erx * 2, height: ery * 2)
            ctx.stroke(
                Path(ellipseIn: rect),
                with: .color(c.lineColor.opacity(0.45)),
                style: StrokeStyle(lineWidth: 0.7, dash: [2, 5])
            )
        }

        // 2. Spokes (worn thicker & warmer with cumulative station usage)
        for station in StationId.allCases {
            let p = stationPoint(station)
            let a = edgePoint(from: core, toward: p, radius: Self.hubR)
            let b = edgePoint(from: p, toward: core, radius: Self.nodeR)
            let count = board.counts[station] ?? 0
            let worn = min(1.0, log2(1.0 + Double(count)) / 7.0)
            let width = CGFloat(1.0 + 2.6 * worn)
            let isEmphasized = (hoveredStation == station || selectedStation == station)

            var spokePath = Path()
            spokePath.move(to: a)
            spokePath.addLine(to: b)

            ctx.stroke(
                spokePath,
                with: .color(c.spokeColor),
                style: StrokeStyle(lineWidth: width, lineCap: .round)
            )
            if worn > 0 || isEmphasized {
                let tint = (station == .memory) ? c.memColor : c.accentColor
                let alpha = max(worn * 0.55, isEmphasized ? 0.35 : 0)
                ctx.stroke(
                    spokePath,
                    with: .color(tint.opacity(alpha)),
                    style: StrokeStyle(lineWidth: width + (isEmphasized ? 0.4 : 0), lineCap: .round)
                )
            }
        }

        // 3. Station Under-Layers (ambient glow, radar beat ripple, dual clock hands)
        for station in StationId.allCases {
            drawStationUnder(ctx: &ctx, station: station, recent: recent, now: now, isStill: isStill)
        }

        // 4. Curved Quadratic Route Trail (between consecutive main-loop stations)
        drawRouteTrail(ctx: &ctx, entries: Array(board.entries.suffix(BoardEngine.shownLimit)), now: now, isStill: isStill)

        // 5. Active Beams, Outbound Pulses, Landing Ripples & Return Pulses
        drawBeamsAndPulses(ctx: &ctx, recent: recent, core: core, agentsAt: agentsAt, now: now, isStill: isStill)

        // 6. Station Over-Layers (nodes, icons, haloed labels, counts, ×N & fault badges)
        for station in StationId.allCases {
            drawStationOver(ctx: &ctx, station: station, recent: recent, now: now)
        }

        // 7. Orbiting Subagent Crew Dots around Agents station
        drawOrbitingCrew(ctx: &ctx, agentsAt: agentsAt, now: now, isStill: isStill)

        // 8. Center Core (breathing halo, context window ring, core name, model name, switch & done waves)
        drawCore(ctx: &ctx, core: core, recent: recent, anyRunning: anyRunning, now: now, isStill: isStill)
    }

    // MARK: - Station Under-Layer

    private func drawStationUnder(
        ctx: inout GraphicsContext,
        station: StationId,
        recent: [BoardEntry],
        now: TimeInterval,
        isStill: Bool
    ) {
        let p = stationPoint(station)
        let own = recent.filter { $0.station == station }
        let running = own.filter { $0.status == .run }
        let latest = own.last
        let since = latest.map { max(0, now - ($0.endedAt ?? $0.startedAt)) } ?? .infinity
        let alarm = own.last { $0.status.isFault }
        let alarmAge = alarm.map { max(0, now - ($0.endedAt ?? $0.startedAt)) } ?? .infinity

        let isAlarm = alarmAge < BoardEngine.alarmDur
        let isLit = !running.isEmpty || since < BoardEngine.glowDur
        let mainColor = (station == .memory) ? palette.memColor : palette.accentColor
        let hotColor = (station == .memory) ? palette.memHotColor : palette.hotColor
        let activeColor = isAlarm ? palette.redColor : mainColor

        // Ambient luminous radial glow halo (soft feathered light instead of flat hard-edged disc)
        if isLit || isAlarm {
            let haloAlpha: Double
            if !running.isEmpty && !isAlarm {
                haloAlpha = 0.24
            } else {
                let age = isAlarm ? alarmAge : since
                let span = isAlarm ? BoardEngine.alarmDur : BoardEngine.glowDur
                let progress = min(1.0, max(0.0, age / span))
                haloAlpha = 0.34 * (1.0 - progress)
            }
            if haloAlpha > 0.004 {
                let outerR = Self.nodeR + 16
                let rect = CGRect(x: p.x - outerR, y: p.y - outerR, width: outerR * 2, height: outerR * 2)
                let grad = Gradient(stops: [
                    .init(color: activeColor.opacity(haloAlpha), location: 0.0),
                    .init(color: activeColor.opacity(haloAlpha * 0.72), location: 0.58),
                    .init(color: activeColor.opacity(haloAlpha * 0.25), location: 0.80),
                    .init(color: activeColor.opacity(0.0), location: 1.0)
                ])
                ctx.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(grad, center: p, startRadius: Self.nodeR * 0.6, endRadius: outerR)
                )
            }
        }

        // Running pulse beat + dual clock hands (1 min inner, 10 min outer)
        if !running.isEmpty {
            let oldestStart = running.map(\.startedAt).min() ?? now
            let elapsed = max(0, now - oldestStart)

            if !isStill {
                let beatPeriod = 1.4
                let frac = (elapsed.truncatingRemainder(dividingBy: beatPeriod)) / beatPeriod
                let r = Self.nodeR + CGFloat(frac) * 15.0
                let alpha = 0.9 * (1.0 - frac)
                if alpha > 0.01 {
                    let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                    ctx.stroke(
                        Path(ellipseIn: rect),
                        with: .color(activeColor.opacity(alpha)),
                        style: StrokeStyle(lineWidth: 1.3)
                    )
                }
            }

            // Inner clock hand (60s lap, repeating)
            let innerFrac = (elapsed.truncatingRemainder(dividingBy: 60.0)) / 60.0
            drawClockArc(ctx: &ctx, center: p, radius: Self.nodeR + 4, progress: innerFrac, color: hotColor, lineWidth: 2.2)

            // Outer clock hand (600s lap, clamps at full circle)
            let outerFrac = min(1.0, elapsed / 600.0)
            drawClockArc(ctx: &ctx, center: p, radius: Self.nodeR + 8, progress: outerFrac, color: hotColor.opacity(0.85), lineWidth: 1.2)
        }

        // Subtle selection / hover ring (only visible when user interacts)
        if selectedStation == station || hoveredStation == station {
            let r = Self.nodeR + 5.5
            let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
            let alpha = selectedStation == station ? 0.65 : 0.30
            ctx.stroke(
                Path(ellipseIn: rect),
                with: .color(mainColor.opacity(alpha)),
                style: StrokeStyle(lineWidth: 1.0, dash: selectedStation == station ? [] : [3, 3])
            )
        }
    }

    private func drawClockArc(
        ctx: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        progress: Double,
        color: Color,
        lineWidth: CGFloat
    ) {
        guard progress > 0.002 else { return }
        var arc = Path()
        arc.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360.0 * progress),
            clockwise: false
        )
        ctx.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
    }

    // MARK: - Route Trail

    private func drawRouteTrail(ctx: inout GraphicsContext, entries: [BoardEntry], now: TimeInterval, isStill: Bool) {
        let stops = BoardEngine.routeOf(entries)
        guard stops.count >= 2 else { return }
        let n = StationId.allCases.count

        for k in 1..<stops.count {
            let fromStop = stops[k - 1]
            let toStop = stops[k]
            let age = max(0, now - toStop.at)
            if age >= BoardEngine.trailHoldDur + BoardEngine.trailFadeDur { continue }

            let i = fromStop.station.ringIndex
            let j = toStop.station.ringIndex
            var steps = (((j - i) % n) + n) % n
            if steps > n / 2 { steps -= n }

            let bendIdx = min(abs(steps), Self.bendFactors.count - 1)
            let bend = pointAt(angle: angle(for: Double(i) + Double(steps) / 2.0), factor: Self.bendFactors[bendIdx])
            let a = edgePoint(from: stationPoint(fromStop.station), toward: bend, radius: Self.nodeR + 4)
            let b = edgePoint(from: stationPoint(toStop.station), toward: bend, radius: Self.nodeR + 4)

            let isHead = (k == stops.count - 1)
            let baseOpacity = 0.12 + (0.5 * Double(k)) / Double(stops.count - 1)
            let fadeMult: Double
            if age <= BoardEngine.trailHoldDur {
                fadeMult = 1.0
            } else {
                fadeMult = max(0.0, 1.0 - (age - BoardEngine.trailHoldDur) / BoardEngine.trailFadeDur)
            }
            let opacity = baseOpacity * fadeMult
            guard opacity > 0.005 else { continue }

            var curve = Path()
            curve.move(to: a)
            curve.addQuadCurve(to: b, control: bend)

            let drawFraction: CGFloat = (isHead && !isStill) ? CGFloat(min(1.0, max(0.0, age / 0.5))) : 1.0
            let trimmed = drawFraction < 0.999 ? curve.trimmedPath(from: 0, to: drawFraction) : curve

            ctx.stroke(
                trimmed,
                with: .color(palette.trailColor.opacity(opacity)),
                style: StrokeStyle(lineWidth: isHead ? 1.5 : 1.1, lineCap: .round)
            )

            // Head arrival dot
            if isHead {
                let dotAppear: Double = isStill ? 1.0 : min(1.0, max(0.0, (age - 0.40) / 0.15))
                let dotOpacity = 0.85 * dotAppear * fadeMult
                if dotOpacity > 0.01 {
                    let dotRect = CGRect(x: b.x - 2.4, y: b.y - 2.4, width: 4.8, height: 4.8)
                    ctx.fill(Path(ellipseIn: dotRect), with: .color(palette.trailColor.opacity(dotOpacity)))
                }
            }
        }
    }

    // MARK: - Beams, Pulses & Ripples

    private func drawBeamsAndPulses(
        ctx: inout GraphicsContext,
        recent: [BoardEntry],
        core: CGPoint,
        agentsAt: CGPoint,
        now: TimeInterval,
        isStill: Bool
    ) {
        func ends(for e: BoardEntry) -> (CGPoint, CGPoint) {
            let p = stationPoint(e.station)
            let start = (e.from == .agents) ? agentsAt : core
            let startRadius = (e.from == .agents) ? Self.nodeR : Self.hubR
            return (edgePoint(from: start, toward: p, radius: startRadius), edgePoint(from: p, toward: start, radius: Self.nodeR))
        }

        func laneOffset(in list: [BoardEntry], for entry: BoardEntry) -> CGFloat {
            let peers = list.filter { $0.station == entry.station && $0.from == entry.from }
            guard let idx = peers.firstIndex(where: { $0.id == entry.id }) else { return 0 }
            return (CGFloat(idx) - CGFloat(peers.count - 1) / 2.0) * 5.0
        }

        // Beams
        let beams = recent.filter { now - $0.startedAt >= 0 && now - $0.startedAt < BoardEngine.glowDur * 0.5 }.suffix(10)
        for e in beams {
            let (a, b) = ends(for: e)
            let age = now - e.startedAt
            let alpha = 0.75 * max(0.0, 1.0 - age / (BoardEngine.glowDur * 0.5))
            guard alpha > 0.01 else { continue }
            let color = e.status.isFault ? palette.redColor : (e.station == .memory ? palette.memColor : palette.accentColor)
            var line = Path()
            line.move(to: a)
            line.addLine(to: b)
            ctx.stroke(
                line,
                with: .color(color.opacity(alpha)),
                style: StrokeStyle(
                    lineWidth: 1.4,
                    lineCap: .round,
                    dash: e.from == .inbound ? [3, 4] : []
                )
            )
        }

        guard !isStill else { return }

        // Outbound flights + landing ripples
        let flights = Array(recent.filter { now - $0.startedAt >= 0 && now - $0.startedAt < BoardEngine.pulseDur + BoardEngine.rippleDur }.suffix(14))
        for e in flights {
            let (baseA, baseB) = ends(for: e)
            let (a, b) = aside(baseA, baseB, offset: laneOffset(in: flights, for: e))
            let age = now - e.startedAt
            let hotColor = e.status == .block ? palette.redColor : (e.station == .memory ? palette.memHotColor : palette.hotColor)

            if e.from == .inbound {
                drawPulse(ctx: &ctx, from: b, to: a, color: hotColor, age: age, radius: 3.8, isHollow: true)
                drawRipple(ctx: &ctx, center: core, baseRadius: Self.hubR - 2, color: hotColor, age: age)
            } else {
                drawPulse(ctx: &ctx, from: a, to: b, color: hotColor, age: age, radius: 3.8, isHollow: false)
                drawRipple(ctx: &ctx, center: stationPoint(e.station), baseRadius: Self.nodeR, color: hotColor, age: age)
            }
        }

        // Return pulses
        let returns = Array(recent.filter {
            guard let ended = $0.endedAt, $0.from != .inbound else { return false }
            let age = now - ended
            return age >= 0 && age < BoardEngine.pulseDur + BoardEngine.rippleDur
        }.suffix(14))

        for e in returns {
            guard let ended = e.endedAt else { continue }
            let (baseA, baseB) = ends(for: e)
            let (a, b) = aside(baseA, baseB, offset: laneOffset(in: returns, for: e))
            let color = (e.status == .ok) ? palette.ashColor : palette.redColor
            drawPulse(ctx: &ctx, from: b, to: a, color: color, age: now - ended, radius: 2.6, isHollow: false)
        }
    }

    private func drawPulse(
        ctx: inout GraphicsContext,
        from a: CGPoint,
        to b: CGPoint,
        color: Color,
        age: TimeInterval,
        radius: CGFloat,
        isHollow: Bool
    ) {
        let tailCount = isHollow ? 0 : 2
        for k in stride(from: tailCount, through: 0, by: -1) {
            let localAge = age - Double(k) * 0.045
            guard localAge >= 0 && localAge <= BoardEngine.pulseDur else { continue }
            let t = localAge / BoardEngine.pulseDur
            let peak = 1.0 - 0.36 * Double(k)
            let alpha: Double = t <= 0.82 ? peak : peak * (1.0 - (t - 0.82) / 0.18)
            guard alpha > 0.01 else { continue }

            let x = a.x + (b.x - a.x) * CGFloat(t)
            let y = a.y + (b.y - a.y) * CGFloat(t)
            let r = radius * CGFloat(1.0 - 0.27 * Double(k))
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)

            if isHollow {
                ctx.stroke(Path(ellipseIn: rect), with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: 1.4))
            } else {
                // Subtle soft glow behind head orb for crisp luminous presence
                if k == 0 {
                    let glowR = r * 2.1
                    let glowRect = CGRect(x: x - glowR, y: y - glowR, width: glowR * 2, height: glowR * 2)
                    ctx.fill(Path(ellipseIn: glowRect), with: .color(color.opacity(alpha * 0.22)))
                }
                ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(alpha)))
            }
        }
    }

    private func drawRipple(
        ctx: inout GraphicsContext,
        center: CGPoint,
        baseRadius: CGFloat,
        color: Color,
        age: TimeInterval
    ) {
        let localAge = age - BoardEngine.pulseDur
        guard localAge >= 0 && localAge <= BoardEngine.rippleDur else { return }
        let t = localAge / BoardEngine.rippleDur
        let r = baseRadius + CGFloat(t) * 11.0
        let alpha = 0.7 * (1.0 - t)
        guard alpha > 0.01 else { return }
        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        ctx.stroke(Path(ellipseIn: rect), with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: 1.2))
    }

    // MARK: - Station Over-Layer

    private func drawStationOver(
        ctx: inout GraphicsContext,
        station: StationId,
        recent: [BoardEntry],
        now: TimeInterval
    ) {
        let p = stationPoint(station)
        let count = board.counts[station] ?? 0
        let own = recent.filter { $0.station == station }
        let running = own.filter { $0.status == .run }
        let latest = own.last
        let since = latest.map { max(0, now - ($0.endedAt ?? $0.startedAt)) } ?? .infinity
        let alarm = own.last { $0.status.isFault }
        let alarmAge = alarm.map { max(0, now - ($0.endedAt ?? $0.startedAt)) } ?? .infinity

        let isAlarm = alarmAge < BoardEngine.alarmDur
        let isLit = !running.isEmpty || since < BoardEngine.glowDur
        let mainColor = (station == .memory) ? palette.memColor : palette.accentColor
        let hotColor = (station == .memory) ? palette.memHotColor : palette.hotColor
        let activeColor = isAlarm ? palette.redColor : mainColor

        // Node circle body (with delicate ambient tint when active/running)
        let nodeRect = CGRect(x: p.x - Self.nodeR, y: p.y - Self.nodeR, width: Self.nodeR * 2, height: Self.nodeR * 2)
        let nodePath = Path(ellipseIn: nodeRect)
        ctx.fill(nodePath, with: .color(palette.raisedColor))
        if !running.isEmpty || isAlarm {
            ctx.fill(nodePath, with: .color(activeColor.opacity(isAlarm ? 0.09 : 0.06)))
        }
        ctx.stroke(nodePath, with: .color(palette.lineColor), style: StrokeStyle(lineWidth: 1.2))

        // Active / cooling colored ring overlay
        if !running.isEmpty {
            ctx.stroke(nodePath, with: .color(activeColor), style: StrokeStyle(lineWidth: 1.25))
        } else if isLit || isAlarm {
            let age = isAlarm ? alarmAge : since
            let span = isAlarm ? BoardEngine.alarmDur : BoardEngine.glowDur
            let alpha = max(0.0, 1.0 - age / span)
            if alpha > 0.01 {
                ctx.stroke(nodePath, with: .color(activeColor.opacity(alpha)), style: StrokeStyle(lineWidth: 1.25))
            }
        }

        // Vector station icon
        let glyphColor: Color
        if isAlarm {
            glyphColor = palette.redColor
        } else if isLit {
            glyphColor = hotColor
        } else if station == .memory && count > 0 {
            glyphColor = mainColor
        } else {
            glyphColor = palette.ashColor
        }

        let iconPath = StationIcons.path(for: station)
            .applying(CGAffineTransform(translationX: p.x, y: p.y))
        ctx.stroke(
            iconPath,
            with: .color(glyphColor),
            style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)
        )

        // Station label with ground-colored knockout rim (matches SVG `paint-order="stroke"`)
        let labelText = setup.strings.stationName(station)
        let labelColor = (isLit || isAlarm || selectedStation == station) ? palette.boneColor : palette.ashColor
        drawRimText(
            ctx: &ctx,
            text: labelText,
            at: CGPoint(x: p.x, y: p.y + Self.nodeR + 12.5),
            font: .system(size: 11.5, weight: .regular, design: .monospaced),
            color: labelColor
        )

        // Count line (including Memory `↓pushed` + optional `· 42k` contextCost)
        if count > 0 {
            let pushed = (station == .memory) ? min(count, board.pushed) : 0
            let asked = count - pushed
            let spentTokens = setup.contextCost ? (board.spent[station] ?? 0) : 0
            let costSuffix = spentTokens > 0 ? " · \(ActionClassifier.formatTokens(spentTokens))" : ""

            let countY = p.y + Self.nodeR + 25.5
            if pushed > 0 {
                let prefix = asked > 0 ? "\(asked) " : ""
                let pushedStr = "↓\(pushed)"
                let combined = Text(prefix).foregroundColor(palette.dimColor)
                    + Text(pushedStr).foregroundColor(mainColor)
                    + Text(costSuffix).foregroundColor(palette.dimColor)
                drawRimRichText(
                    ctx: &ctx,
                    plainForRim: "\(prefix)\(pushedStr)\(costSuffix)",
                    rich: combined,
                    at: CGPoint(x: p.x, y: countY),
                    font: .system(size: 9.5, weight: .regular, design: .monospaced)
                )
            } else {
                drawRimText(
                    ctx: &ctx,
                    text: "\(count)\(costSuffix)",
                    at: CGPoint(x: p.x, y: countY),
                    font: .system(size: 9.5, weight: .regular, design: .monospaced),
                    color: palette.dimColor
                )
            }
        }

        // Top-right parallel running count badge (`×3`)
        let corner = Self.nodeR * 0.74
        if running.count > 1 {
            let bx = p.x + corner
            let by = p.y - corner
            let br: CGFloat = 8.2
            let bRect = CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)
            ctx.fill(Path(ellipseIn: bRect), with: .color(palette.raisedColor))
            ctx.stroke(Path(ellipseIn: bRect), with: .color(activeColor), style: StrokeStyle(lineWidth: 1.0))
            let badgeText = Text("×\(running.count)")
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                .foregroundColor(hotColor)
            ctx.draw(badgeText, at: CGPoint(x: bx, y: by), anchor: .center)
        }

        // Top-left red fault count badge (`1` .. `99+`)
        let faults = board.faults[station] ?? 0
        if faults > 0 {
            let fx = p.x - corner
            let fy = p.y - corner
            let fr: CGFloat = 7.6
            let fRect = CGRect(x: fx - fr, y: fy - fr, width: fr * 2, height: fr * 2)
            ctx.fill(Path(ellipseIn: fRect), with: .color(palette.redColor))
            let faultLabel = faults > 99 ? "99+" : "\(faults)"
            let fText = Text(faultLabel)
                .font(.system(size: 8.8, weight: .bold, design: .monospaced))
                .foregroundColor(palette.groundColor)
            ctx.draw(fText, at: CGPoint(x: fx, y: fy), anchor: .center)
        }
    }

    // MARK: - Orbiting Subagent Crew

    private func drawOrbitingCrew(ctx: inout GraphicsContext, agentsAt: CGPoint, now: TimeInterval, isStill: Bool) {
        let crew = Array(board.agents.prefix(6))
        guard !crew.isEmpty else { return }
        let lap = 7.0
        let orbitR = Self.nodeR + 6.0

        for k in 0..<crew.count {
            let baseAngle = (2.0 * .pi * Double(k)) / Double(crew.count)
            let theta: Double
            if isStill {
                theta = baseAngle
            } else {
                let phase = (now.truncatingRemainder(dividingBy: lap) / lap) * 2.0 * .pi
                theta = baseAngle + phase
            }
            let cx = agentsAt.x + orbitR * CGFloat(sin(theta))
            let cy = agentsAt.y - orbitR * CGFloat(cos(theta))
            let dotRect = CGRect(x: cx - 3, y: cy - 3, width: 6, height: 6)
            ctx.fill(Path(ellipseIn: dotRect), with: .color(palette.hotColor))
        }
    }

    // MARK: - Center Core & Context Window Ring

    private func drawCore(
        ctx: inout GraphicsContext,
        core: CGPoint,
        recent: [BoardEntry],
        anyRunning: Bool,
        now: TimeInterval,
        isStill: Bool
    ) {
        // Breathing luminous radial glow behind core
        let period = anyRunning ? 1.6 : 4.8
        let breathR: CGFloat
        let breathAlpha: Double
        if isStill {
            breathR = Self.coreR + 14
            breathAlpha = anyRunning ? 0.22 : 0.11
        } else {
            let phase = (now.truncatingRemainder(dividingBy: period)) / period
            let wave = 0.5 - 0.5 * cos(phase * 2.0 * .pi)
            breathR = Self.coreR + 8.0 + CGFloat(wave) * 14.0
            let peak = anyRunning ? 0.28 : 0.15
            breathAlpha = 0.07 + wave * (peak - 0.07)
        }
        let breathRect = CGRect(x: core.x - breathR, y: core.y - breathR, width: breathR * 2, height: breathR * 2)
        let coreGlow = Gradient(stops: [
            .init(color: palette.accentColor.opacity(breathAlpha), location: 0.0),
            .init(color: palette.accentColor.opacity(breathAlpha * 0.55), location: 0.65),
            .init(color: palette.accentColor.opacity(0.0), location: 1.0)
        ])
        ctx.fill(
            Path(ellipseIn: breathRect),
            with: .radialGradient(coreGlow, center: core, startRadius: Self.coreR * 0.8, endRadius: breathR)
        )

        // Core circle
        let coreRect = CGRect(x: core.x - Self.coreR, y: core.y - Self.coreR, width: Self.coreR * 2, height: Self.coreR * 2)
        let corePath = Path(ellipseIn: coreRect)
        ctx.fill(corePath, with: .color(palette.raisedColor))
        if anyRunning {
            ctx.fill(corePath, with: .color(palette.accentColor.opacity(0.035)))
        }
        ctx.stroke(
            corePath,
            with: .color(anyRunning ? palette.accentColor : palette.lineColor),
            style: StrokeStyle(lineWidth: 1.3)
        )

        // Context Window Ring (`r = CORE + 5 = 45`)
        if let pct = board.contextPercent {
            let full = max(0, min(100, Int(pct.rounded())))
            let ringR = Self.coreR + 5.0
            let ringRect = CGRect(x: core.x - ringR, y: core.y - ringR, width: ringR * 2, height: ringR * 2)
            ctx.stroke(
                Path(ellipseIn: ringRect),
                with: .color(palette.lineColor.opacity(0.7)),
                style: StrokeStyle(lineWidth: 2.2)
            )
            if full > 0 {
                let ringColor = full >= 90 ? palette.redColor : (full >= 70 ? palette.accentColor : palette.ashColor)
                var arc = Path()
                arc.addArc(
                    center: core,
                    radius: ringR,
                    startAngle: .degrees(-90),
                    endAngle: .degrees(-90 + 360.0 * Double(full) / 100.0),
                    clockwise: false
                )
                ctx.stroke(arc, with: .color(ringColor), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
            let pctText = Text("\(full)%")
                .font(.system(size: 8.2, weight: .regular, design: .monospaced))
                .foregroundColor(palette.dimColor)
            ctx.draw(pctText, at: CGPoint(x: core.x, y: core.y - 22), anchor: .center)
        }

        // Core Name & Model Name (Swiss-watch dial spacing inside CORE = 40)
        let coreLabel = setup.sanitizedCore
        let coreSize = min(16.5, 60.0 / (0.76 * Double(max(1, coreLabel.count))))
        let hasModel = board.model != nil && !(board.model ?? "").isEmpty

        let switchAge = board.switchedAt.map { now - $0 } ?? .infinity
        let isSwitching = switchAge >= 0 && switchAge < BoardEngine.switchDur

        let nameText = Text(coreLabel)
            .font(.system(size: coreSize, weight: .medium, design: .monospaced))
            .tracking(coreSize * 0.145)
            .foregroundColor(palette.boneColor)
        ctx.draw(nameText, at: CGPoint(x: core.x, y: core.y + (hasModel ? -2.5 : 0)), anchor: .center)

        if let model = board.model, !model.isEmpty {
            let short = ActionClassifier.shortModel(model)
            let modelFontSize = CGFloat(min(8.8, max(6.8, 56.0 / (0.64 * Double(max(4, short.count))))))
            let modelText = Text(short)
                .font(.system(size: modelFontSize, weight: .regular, design: .monospaced))
                .foregroundColor(isSwitching ? palette.hotColor : palette.ashColor)
            ctx.draw(modelText, at: CGPoint(x: core.x, y: core.y + 15.5), anchor: .center)
        }

        // Model Switch Resonance Rings (core + Model station)
        if isSwitching && !isStill {
            let modelPt = stationPoint(.model)
            let frac = (switchAge.truncatingRemainder(dividingBy: 1.6)) / 1.6
            let alpha = 0.7 * (1.0 - frac)
            if alpha > 0.01 {
                for (pt, baseR) in [(core, Self.coreR), (modelPt, Self.nodeR)] {
                    let r = baseR + CGFloat(frac) * 26.0
                    let rect = CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                    ctx.stroke(Path(ellipseIn: rect), with: .color(palette.boneColor.opacity(alpha)), style: StrokeStyle(lineWidth: 1.4))
                }
            }
        }

        // Answer Ready expanding wave ring from Core
        if let done = recent.last(where: { $0.mark == .done }), !isStill {
            let age = now - done.startedAt
            if age >= 0 && age < BoardEngine.doneDur {
                let frac = age / BoardEngine.doneDur
                let r = Self.coreR + CGFloat(frac) * 38.0
                let alpha = 0.6 * (1.0 - frac)
                let rect = CGRect(x: core.x - r, y: core.y - r, width: r * 2, height: r * 2)
                ctx.stroke(Path(ellipseIn: rect), with: .color(palette.boneColor.opacity(alpha)), style: StrokeStyle(lineWidth: 1.6))
            }
        }
    }

    // MARK: - Knockout Halo Typography

    /// Renders crisp text with a smooth 12-tap ground-colored knockout rim behind it (matching SVG `stroke-width="3.5"`),
    /// so route trails passing underneath never cut through letters.
    private func drawRimText(
        ctx: inout GraphicsContext,
        text: String,
        at point: CGPoint,
        font: Font,
        color: Color
    ) {
        let rim = Text(text).font(font).foregroundColor(palette.groundColor)
        let r: CGFloat = 2.0
        for step in 0..<12 {
            let a = (Double(step) * 2.0 * .pi) / 12.0
            ctx.draw(rim, at: CGPoint(x: point.x + r * CGFloat(cos(a)), y: point.y + r * CGFloat(sin(a))), anchor: .center)
        }
        ctx.draw(Text(text).font(font).foregroundColor(color), at: point, anchor: .center)
    }

    private func drawRimRichText(
        ctx: inout GraphicsContext,
        plainForRim: String,
        rich: Text,
        at point: CGPoint,
        font: Font
    ) {
        let rim = Text(plainForRim).font(font).foregroundColor(palette.groundColor)
        let r: CGFloat = 2.0
        for step in 0..<12 {
            let a = (Double(step) * 2.0 * .pi) / 12.0
            ctx.draw(rim, at: CGPoint(x: point.x + r * CGFloat(cos(a)), y: point.y + r * CGFloat(sin(a))), anchor: .center)
        }
        ctx.draw(rich.font(font), at: point, anchor: .center)
    }
}

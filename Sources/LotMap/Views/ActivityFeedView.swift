import SwiftUI

/// The "Line of Now" and foldable monospace Activity Feed below the radial map,
/// replicating `lot-map/hooks/pane.tsx` with Retina crispness, editorial alignment, and interactive row expansion.
public struct ActivityFeedView: View {
    public let board: BoardState
    public let setup: MapSetup
    public let palette: LotPalette
    @Binding public var selectedStation: StationId?
    @Binding public var hoveredStation: StationId?
    @Binding public var openRowId: String?
    public var isSnapshotMode: Bool = false

    private let longLabelThreshold = 28

    public init(
        board: BoardState,
        setup: MapSetup,
        palette: LotPalette,
        selectedStation: Binding<StationId?>,
        hoveredStation: Binding<StationId?>,
        openRowId: Binding<String?>,
        isSnapshotMode: Bool = false
    ) {
        self.board = board
        self.setup = setup
        self.palette = palette
        self._selectedStation = selectedStation
        self._hoveredStation = hoveredStation
        self._openRowId = openRowId
        self.isSnapshotMode = isSnapshotMode
    }

    public var body: some View {
        let t = setup.strings
        let summary = BoardEngine.nowSummary(board: board, strings: t)
        let maxRows = setup.logRows == .fill ? (isSnapshotMode ? 14 : 40) : BoardEngine.listRowsDefault
        let rows = BoardEngine.foldRows(
            board.entries,
            maxRows: maxRows,
            apartBySubagent: setup.subagentNames,
            stationFilter: selectedStation
        )
        let turnDurations = BoardEngine.turnDurationsMs(for: board.entries)
        let stationColChars = max(8, t.stations.values.map(\.count).max() ?? 8)

        VStack(alignment: .leading, spacing: 11) {
            // Subtle architectural hairline divider between map and feed
            Rectangle()
                .fill(palette.lineColor.opacity(0.28))
                .frame(height: 0.5)
                .padding(.bottom, 2)

            // Line of Now + hover telemetry hint or active station filter chip
            HStack(spacing: 8) {
                Text(summary.what)
                    .font(.system(size: setup.textSize.nowPointSize, weight: .medium, design: .monospaced))
                    .foregroundColor(palette.boneColor)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                if let filter = selectedStation {
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selectedStation = nil
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(t.stationName(filter))
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .semibold))
                        }
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(filter == .memory ? palette.memHotColor : palette.hotColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule()
                                .fill(palette.raisedColor)
                                .overlay(
                                    Capsule()
                                        .stroke((filter == .memory ? palette.memColor : palette.accentColor).opacity(0.55), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                } else if let hover = hoveredStation {
                    let count = board.counts[hover] ?? 0
                    let spent = setup.contextCost ? (board.spent[hover] ?? 0) : 0
                    let detail = spent > 0
                        ? "\(t.stationName(hover)) · \(count) · \(ActionClassifier.formatTokens(spent))"
                        : "\(t.stationName(hover)) · \(count)"
                    Text(detail)
                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                        .foregroundColor(palette.dimColor)
                        .lineLimit(1)
                }
            }

            // Activity rows
            if rows.isEmpty {
                Text(selectedStation != nil ? "No activity on \(t.stationName(selectedStation!)) yet." : t.nothingYet)
                    .font(.system(size: setup.textSize.pointSize, weight: .regular, design: .monospaced))
                    .foregroundColor(palette.dimColor)
                    .padding(.top, 2)
                Spacer(minLength: 0)
            } else if isSnapshotMode {
                VStack(alignment: .leading, spacing: 4.5) {
                    ForEach(rows) { row in
                        feedRowView(
                            row: row,
                            strings: t,
                            stationColChars: stationColChars,
                            turnDurationMs: turnDurations[row.entry.id]
                        )
                    }
                }
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4.5) {
                        ForEach(rows) { row in
                            feedRowView(
                                row: row,
                                strings: t,
                                stationColChars: stationColChars,
                                turnDurationMs: turnDurations[row.entry.id]
                            )
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
    }

    @ViewBuilder
    private func feedRowView(
        row: FeedRow,
        strings t: LotStrings,
        stationColChars: Int,
        turnDurationMs: Int?
    ) -> some View {
        let entry = row.entry
        let isSwitch = entry.mark == .switch
        let markGlyph: String = isSwitch ? "◆" : (entry.status == .run ? "●" : (entry.status == .ok ? "·" : "✕"))

        let rowColor: Color = {
            if entry.status == .run { return palette.runningBlueColor }
            if isSwitch { return palette.accentColor }
            if entry.status.isFault { return palette.redColor }
            return palette.ashColor
        }()

        let durationText: String = {
            if entry.endedAt == nil { return t.running }
            if let whole = turnDurationMs, whole > 0 { return t.formatDuration(ms: whole) }
            if row.tookMs > 0 { return t.formatDuration(ms: row.tookMs) }
            return "—"
        }()
        let isMoment = durationText == "—"

        let costText: String = {
            guard setup.contextCost, let tok = row.tokens, tok > 0 else { return "" }
            return " \(row.isShared ? "~" : "")+\(ActionClassifier.formatTokens(tok))"
        }()

        let stationName = t.stationName(entry.station)
        let paddedStation = stationName.padding(toLength: stationColChars, withPad: " ", startingAt: 0)
        let foldedSuffix = row.times > 1 ? "  +\(row.times - 1)" : ""
        let isLong = entry.label.count > longLabelThreshold
        let isOpen = isLong && openRowId == entry.id

        let rowOpacity: Double = (entry.status == .ok && !isSwitch) ? 0.80 : 1.0

        HStack(alignment: .firstTextBaseline, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(markGlyph) ")
                    .foregroundColor(rowColor.opacity(rowOpacity))
                Text("\(paddedStation) ")
                    .foregroundColor(rowColor.opacity(entry.status == .ok && !isSwitch ? 0.65 : rowOpacity))
                Text("\(entry.label)\(foldedSuffix)")
                    .foregroundColor(rowColor.opacity(rowOpacity))
            }
            .font(.system(size: setup.textSize.pointSize, weight: .regular, design: .monospaced))
            .lineLimit(isOpen ? nil : 1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)

            if isLong {
                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        openRowId = isOpen ? nil : entry.id
                    }
                } label: {
                    Text(isOpen ? "▾" : "▸")
                        .font(.system(size: setup.textSize.pointSize - 0.5, weight: .regular, design: .monospaced))
                        .foregroundColor(palette.dimColor)
                        .frame(width: 11)
                }
                .buttonStyle(.plain)
            }

            Text("\(durationText)\(costText)")
                .font(.system(size: setup.textSize.pointSize, weight: .regular, design: .monospaced).monospacedDigit())
                .foregroundColor(isMoment ? palette.dimColor : rowColor.opacity(rowOpacity))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if isLong {
                withAnimation(.easeOut(duration: 0.14)) {
                    openRowId = isOpen ? nil : entry.id
                }
            }
        }
    }
}

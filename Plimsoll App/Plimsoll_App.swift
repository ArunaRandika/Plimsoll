//
//  Plimsoll_App.swift
//  Plimsoll App
//
//  Created by Aruna Randika on 2026-12-04.
//

import SwiftUI
import WidgetKit

/// Reads the snapshot the app writes. No subprocess, no network: the extension is sandboxed.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        let snapshot = Self.load()
        completion(UsageEntry(date: .now, snapshot: context.isPreview ? snapshot ?? .preview : snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let now = Date.now
        let snapshot = Self.load()
        // Extra entries at each reset (gauge drops to 0% without the app) and when the data turns stale (dims).
        var dates = [now]
        if let snapshot {
            dates += snapshot.windows.map(\.resetsAt)
            dates.append(snapshot.capturedAt.addingTimeInterval(UsageEntry.staleAfter))
        }
        let entries = Set(dates.filter { $0 >= now }).sorted().map { UsageEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(15 * 60))))
    }

    static func load() -> UsageSnapshot? {
        try? SnapshotCodec.decode(Data(contentsOf: PlimsollPaths.snapshotFile))
    }
}

struct UsageEntry: TimelineEntry {
    static let staleAfter: TimeInterval = 15 * 60

    let date: Date
    let snapshot: UsageSnapshot?

    /// A quit app stops writing, so old data gets dimmed.
    var isStale: Bool {
        guard let snapshot else { return true }
        return date.timeIntervalSince(snapshot.capturedAt) > Self.staleAfter
    }

    func window(_ kind: UsageWindow.Kind) -> UsageWindow? {
        snapshot?.windows.first { $0.kind == kind }
    }
}

struct Plimsoll_AppEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: UsageEntry

    var body: some View {
        if entry.snapshot == nil {
            VStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.33percent").font(.title2)
                Text("Open Plimsoll to start").font(.caption).multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        } else {
            let modelWindow = entry.window(.weekModel)
            let rings = [
                UsageRing(title: "Session", window: entry.window(.session5h), date: entry.date, showsReset: family != .systemSmall),
                UsageRing(title: "Week", window: entry.window(.weekAll), date: entry.date, showsReset: family != .systemSmall),
            ] + (modelWindow.map {
                // Plans without a per-model cap simply get two rings.
                [UsageRing(title: $0.modelName ?? "Model", window: $0, date: entry.date, showsReset: family != .systemSmall)]
            } ?? [])

            Group {
                if family == .systemSmall {
                    // Batteries-style 2×2 grid.
                    Grid(horizontalSpacing: 10, verticalSpacing: 8) {
                        GridRow { rings[0]; rings[1] }
                        if rings.count > 2 { GridRow { rings[2]; Color.clear } }
                    }
                } else {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(rings.indices, id: \.self) { rings[$0].frame(maxWidth: .infinity) }
                    }
                }
            }
            .opacity(entry.isStale ? 0.4 : 1)
        }
    }
}

struct UsageRing: View {
    let title: String
    let window: UsageWindow?
    let date: Date
    let showsReset: Bool

    /// After the reset time the window has rolled over, even if the app hasn't refetched yet.
    private var percent: Double? {
        guard let window else { return nil }
        return window.resetsAt <= date ? 0 : window.usedPercent
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: min(percent ?? 0, 100) / 100)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                // Missing means unknown, never 0%.
                Text(percent.map { "\(Int($0.rounded()))%" } ?? "--")
                    .font(.system(.callout, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: 56, maxHeight: 56)

            Text(title).font(.caption).lineLimit(1).minimumScaleFactor(0.7)

            if showsReset, let window {
                Group {
                    if window.resetsAt <= date {
                        Text("Reset")
                    } else {
                        Text(window.resetsAt, style: .relative)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
        }
    }

    /// Same thresholds as the menu bar dot.
    private var ringColor: Color {
        switch percent ?? 0 {
        case ..<50: .green
        case ..<75: .yellow
        case ..<90: .orange
        default: .red
        }
    }
}

struct Plimsoll_App: Widget {
    let kind: String = "Plimsoll_App"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            Plimsoll_AppEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Claude Usage")
        .description("Session and weekly Claude Code usage.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

extension UsageSnapshot {
    static let preview = UsageSnapshot(
        windows: [
            UsageWindow(kind: .session5h, modelName: nil, usedPercent: 42, resetsAt: .now.addingTimeInterval(2 * 3600)),
            UsageWindow(kind: .weekAll, modelName: nil, usedPercent: 13, resetsAt: .now.addingTimeInterval(3 * 86_400)),
            UsageWindow(kind: .weekModel, modelName: "Fable", usedPercent: 3, resetsAt: .now.addingTimeInterval(3 * 86_400)),
        ],
        capturedAt: .now,
        credentialExpiresAt: nil)
}

#Preview(as: .systemSmall) {
    Plimsoll_App()
} timeline: {
    UsageEntry(date: .now, snapshot: .preview)
}

#Preview(as: .systemMedium) {
    Plimsoll_App()
} timeline: {
    UsageEntry(date: .now, snapshot: .preview)
}

import PlimsollDomain
import SwiftUI
import WidgetKit

/// Batteries-style rings: a 2×2 grid when small, a row when medium.
struct UsageWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsageEntry

    var body: some View {
        if let snapshot = entry.snapshot {
            rings(for: snapshot).opacity(entry.isStale ? 0.4 : 1)
        } else {
            VStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.33percent").font(.title2)
                Text("Open Plimsoll to start").font(.caption).multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func rings(for snapshot: UsageSnapshot) -> some View {
        let showsReset = family != .systemSmall
        let modelWindow = snapshot.window(.weekModel)
        let rings = [
            UsageRingView(title: "Session", window: snapshot.window(.session5h), date: entry.date, showsReset: showsReset),
            UsageRingView(title: "Week", window: snapshot.window(.weekAll), date: entry.date, showsReset: showsReset),
        ] + (modelWindow.map {
            // Plans without a per-model cap simply get two rings.
            [UsageRingView(title: $0.modelName ?? "Model", window: $0, date: entry.date, showsReset: showsReset)]
        } ?? [])

        if family == .systemSmall {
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
}

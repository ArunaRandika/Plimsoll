import PlimsollDomain
import SwiftUI

/// One limit in the dropdown: title, percentage, bar and reset time in local time.
struct UsageRowView: View {
    let row: UsageViewModel.Row
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(row.title).font(.headline)
                Spacer()
                Text(row.window.map { "\($0.percent(at: now))%" } ?? "Unknown").monospacedDigit()
            }
            if let window = row.window {
                ProgressView(value: Double(min(window.percent(at: now), 100)), total: 100)
                    .tint(window.level(at: now).color)
                Group {
                    if window.resetsAt <= now {
                        Text("Reset · waiting for new numbers")
                    } else {
                        Text("Resets \(window.resetsAt, style: .relative) · \(window.resetsAt.formatted(date: .abbreviated, time: .shortened))")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                ProgressView(value: 0, total: 100).opacity(0.3)
            }
        }
    }
}

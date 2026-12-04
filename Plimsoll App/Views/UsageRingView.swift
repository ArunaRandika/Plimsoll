import PlimsollDomain
import SwiftUI

/// One limit as a ring with the percentage inside.
struct UsageRingView: View {
    let title: String
    let window: UsageWindow?
    let date: Date
    let showsReset: Bool

    /// After the reset time the window has rolled over, even if the app hasn't refetched yet.
    private var percent: Int? { window?.percent(at: date) }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle().stroke(.quaternary, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: Double(min(percent ?? 0, 100)) / 100)
                    .stroke(UsageLevel(percent: percent ?? 0).color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                // Missing means unknown, never 0%.
                Text(percent.map { "\($0)%" } ?? "--")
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
}

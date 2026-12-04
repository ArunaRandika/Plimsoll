import AppKit
import PlimsollDomain
import SwiftUI

/// Just the Claude mark, tinted by the level of the window closest to its limit; grey when unknown or stale.
struct MenuBarLabel: View {
    let window: UsageWindow?
    let now: Date
    var isStale = false

    var body: some View {
        Image(nsImage: mark(color))
            .accessibilityLabel(spokenDescription)   // the numbers are no longer visible, so say them
    }

    private var color: NSColor {
        guard let window, !isStale else { return .systemGray }
        return window.level(at: now).nsColor
    }

    private var spokenDescription: String {
        guard let window else { return "Claude usage unknown" }
        return "Claude usage \(shortTitle(window)) \(window.percent(at: now))%" + (isStale ? ", out of date" : "")
    }

    private func shortTitle(_ window: UsageWindow) -> String {
        switch window.kind {
        case .session5h: "5h"
        case .weekAll: "wk"
        case .weekModel: window.modelName ?? "wk"
        }
    }

    /// The Claude mark recolored to `color`; non-template so the menu bar keeps the color.
    private func mark(_ color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            NSImage(resource: .claudeMark).draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        image.isTemplate = false
        return image
    }
}

#Preview("All states") {
    let resets = Date.now.addingTimeInterval(3_600)
    HStack(spacing: 12) {
        ForEach([12.0, 62, 81, 95], id: \.self) { percent in
            MenuBarLabel(window: UsageWindow(kind: .session5h, modelName: nil, usedPercent: percent, resetsAt: resets), now: .now)
        }
        MenuBarLabel(window: UsageWindow(kind: .session5h, modelName: nil, usedPercent: 81, resetsAt: resets), now: .now, isStale: true)
        MenuBarLabel(window: nil, now: .now)
    }
    .padding()
}

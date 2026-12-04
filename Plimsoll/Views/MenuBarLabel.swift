import AppKit
import PlimsollDomain
import SwiftUI

/// Claude mark + `5h 42%`: the window closest to its limit, with the mark tinted by usage level.
struct MenuBarLabel: View {
    let window: UsageWindow?
    let now: Date
    var isStale = false

    var body: some View {
        if let window {
            Image(nsImage: mark(isStale ? .systemGray : window.level(at: now).nsColor))
            Text("\(shortTitle(window)) \(window.percent(at: now))%")
        } else {
            Image(nsImage: mark(.systemGray))
            Text("5h --")
        }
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
    VStack(alignment: .leading, spacing: 8) {
        ForEach([12.0, 62, 81, 95], id: \.self) { percent in
            HStack(spacing: 4) {
                MenuBarLabel(window: UsageWindow(kind: .session5h, modelName: nil, usedPercent: percent, resetsAt: resets), now: .now)
            }
        }
        HStack(spacing: 4) {
            MenuBarLabel(window: UsageWindow(kind: .session5h, modelName: nil, usedPercent: 81, resetsAt: resets), now: .now, isStale: true)
        }
        HStack(spacing: 4) { MenuBarLabel(window: nil, now: .now) }
    }
    .padding()
}

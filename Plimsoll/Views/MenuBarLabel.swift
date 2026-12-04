import AppKit
import PlimsollDomain
import SwiftUI

/// `● 5h 42%`: the window closest to its limit, with a colored dot.
struct MenuBarLabel: View {
    let window: UsageWindow?
    let now: Date

    var body: some View {
        if let window {
            Image(nsImage: dot(window.level(at: now).nsColor))
            Text("\(shortTitle(window)) \(window.percent(at: now))%")
        } else {
            Image(nsImage: dot(.systemGray))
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

    /// Non-template image so the menu bar keeps the color.
    private func dot(_ color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 8, height: 8), flipped: false) { rect in
            color.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}

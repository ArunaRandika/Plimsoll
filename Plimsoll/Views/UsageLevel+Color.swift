import AppKit
import PlimsollDomain
import SwiftUI

extension UsageLevel {
    var nsColor: NSColor {
        switch self {
        case .low: .systemGreen
        case .moderate: .systemYellow
        case .high: .systemOrange
        case .critical: .systemRed
        }
    }

    var color: Color { Color(nsColor: nsColor) }
}

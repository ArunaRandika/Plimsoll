import PlimsollDomain
import SwiftUI

extension UsageLevel {
    var color: Color {
        switch self {
        case .low: .green
        case .moderate: .yellow
        case .high: .orange
        case .critical: .red
        }
    }
}

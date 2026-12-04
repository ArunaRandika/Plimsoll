/// How close a window is to its limit. Each UI maps this to its own color.
public enum UsageLevel: Sendable {
    case low, moderate, high, critical

    /// Under 50, under 75, under 90, then 90 and up.
    public init(percent: Int) {
        switch percent {
        case ..<50: self = .low
        case ..<75: self = .moderate
        case ..<90: self = .high
        default: self = .critical
        }
    }
}

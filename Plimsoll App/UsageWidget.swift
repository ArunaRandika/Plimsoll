import PlimsollDomain
import SwiftUI
import WidgetKit

struct UsageWidget: Widget {
    // Unchanged from the first release so widgets already on the desktop keep working.
    let kind = "Plimsoll_App"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UsageTimelineProvider()) { entry in
            UsageWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Claude Usage")
        .description("Session and weekly Claude Code usage.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    UsageWidget()
} timeline: {
    UsageEntry(date: .now, snapshot: .sample())
}

#Preview(as: .systemMedium) {
    UsageWidget()
} timeline: {
    UsageEntry(date: .now, snapshot: .sample())
}

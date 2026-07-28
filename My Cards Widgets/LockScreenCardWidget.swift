// My Cards Widgets/LockScreenCardWidget.swift
import SwiftUI
import WidgetKit

/// iOS renders today's date beside the inline slot on the lock screen, so the
/// widget shows only the card name.
struct LockScreenCardWidgetView: View {
    var entry: CardWidgetEntry

    var body: some View {
        Text(entry.cardText)
            .containerBackground(.clear, for: .widget)
    }
}

struct LockScreenCardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LockScreenCardWidget", provider: CardSnapshotProvider()) { entry in
            LockScreenCardWidgetView(entry: entry)
        }
        .configurationDisplayName("Next Card")
        .description("The card to use next.")
        .supportedFamilies([.accessoryInline])
    }
}

#Preview(as: .accessoryInline) {
    LockScreenCardWidget()
} timeline: {
    CardWidgetEntry.placeholder
    CardWidgetEntry(date: .now, snapshot: nil)
}

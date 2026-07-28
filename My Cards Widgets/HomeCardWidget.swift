// My Cards Widgets/HomeCardWidget.swift
import SwiftUI
import WidgetKit

/// Single-entry timeline, `.never` policy, shared by both widgets: the app
/// pushes reloads via WidgetSnapshotStore after every successful sync, so the
/// widgets never need to wake themselves. The home widget's relative timestamp
/// ticks live without re-rendering.
struct CardSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> CardWidgetEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (CardWidgetEntry) -> Void) {
        completion(context.isPreview ? .placeholder : .loadCurrent())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CardWidgetEntry>) -> Void) {
        completion(Timeline(entries: [.loadCurrent()], policy: .never))
    }
}

struct HomeCardWidgetView: View {
    var entry: CardWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("MY CARDS")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text(entry.cardText)
                .font(.headline)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
            Spacer()
            if let snapshot = entry.snapshot {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.clockwise")
                    Text(snapshot.lastSyncDate, style: .relative)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct HomeCardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HomeCardWidget", provider: CardSnapshotProvider()) { entry in
            HomeCardWidgetView(entry: entry)
        }
        .configurationDisplayName("Next Card")
        .description("The card to use next, and when its data last refreshed.")
        .supportedFamilies([.systemSmall])
    }
}

#Preview(as: .systemSmall) {
    HomeCardWidget()
} timeline: {
    CardWidgetEntry.placeholder
    CardWidgetEntry(date: .now, snapshot: WidgetSnapshot(firstCardName: nil, lastSyncDate: .now))
    CardWidgetEntry(date: .now, snapshot: nil)
}

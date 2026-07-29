// My Cards Widgets/HomeCardWidget.swift
import SwiftUI
import WidgetKit

/// Single-entry timeline shared by both widgets. The app pushes reloads via
/// WidgetSnapshotStore after every successful sync, but pushes from a background
/// refresh count against WidgetKit's reload budget and can be dropped — so the
/// timeline also asks to be re-read hourly (`.after`) as a fallback; each rerun
/// picks up whatever snapshot is on disk. The home widget's relative timestamp
/// ticks live without re-rendering.
struct CardSnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> CardWidgetEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (CardWidgetEntry) -> Void) {
        completion(context.isPreview ? .placeholder : .loadCurrent())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CardWidgetEntry>) -> Void) {
        let entry = CardWidgetEntry.loadCurrent()
        completion(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(60 * 60))))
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

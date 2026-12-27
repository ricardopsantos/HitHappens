//
//  HitHappensWidgetBundle.swift
//  HitHappensWidget
//

import AppIntents
import SwiftUI
import WidgetKit

@main
struct HitHappensWidgetBundle: WidgetBundle {
    var body: some Widget {
        TrackerWidget()
        FavoritesWidget()
        QuickLogControl()
    }
}

// MARK: - Timeline

struct TrackersEntry: TimelineEntry {
    let date: Date
    let trackers: [QuickLogTracker]

    /// One entry now and one for each of the next midnights, so that "3 days ago" stays right without the app
    static func timeline(_ trackers: [QuickLogTracker], now: Date = Date()) -> Timeline<TrackersEntry> {
        let today = Calendar.current.startOfDay(for: now)
        let midnights = (1...7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
        return Timeline(entries: ([now] + midnights).map { TrackersEntry(date: $0, trackers: trackers) }, policy: .atEnd)
    }

    static let sample = TrackersEntry(date: Date(), trackers: [
        .init(id: "1", name: String(localized: "Coffee"), symbol: "cup.and.saucer", count: 12, lastDate: Date()),
        .init(id: "2", name: String(localized: "Gym"), symbol: "figure.run", count: 7, lastDate: Date().addingTimeInterval(-86400 * 2)),
        .init(id: "3", name: String(localized: "Books"), symbol: "book", count: 3, lastDate: Date().addingTimeInterval(-86400 * 9))
    ])
}

extension QuickLogTracker {
    func lastText(at date: Date) -> String {
        guard let lastDate else { return String(localized: "Never") }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: lastDate), to: calendar.startOfDay(for: date)
        ).day ?? 0
        switch days {
        case ...0: return String(localized: "Today")
        case 1: return String(localized: "Yesterday")
        default: return String(localized: "\(days) days ago")
        }
    }
}

// MARK: - One tracker (Home and Lock Screen)

struct SelectTrackerIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Tracker"

    @Parameter(title: "Tracker")
    var tracker: QuickLogTrackerEntity?
}

struct TrackerProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TrackersEntry { .sample }

    func snapshot(for configuration: SelectTrackerIntent, in context: Context) async -> TrackersEntry {
        let trackers = trackers(for: configuration)
        return context.isPreview && trackers.isEmpty ? .sample : TrackersEntry(date: Date(), trackers: trackers)
    }

    func timeline(for configuration: SelectTrackerIntent, in context: Context) async -> Timeline<TrackersEntry> {
        TrackersEntry.timeline(trackers(for: configuration))
    }

    private func trackers(for configuration: SelectTrackerIntent) -> [QuickLogTracker] {
        let all = QuickLogStore.shared?.trackers ?? []
        guard let selected = configuration.tracker else { return Array(all.prefix(1)) }
        return all.filter { $0.id == selected.id }
    }
}

struct TrackerWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TrackerWidget", intent: SelectTrackerIntent.self, provider: TrackerProvider()) { entry in
            TrackerWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Tracker")
        .description("See one tracker and log it with a tap.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}

struct TrackerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TrackersEntry

    var body: some View {
        if let tracker = entry.trackers.first {
            switch family {
            case .accessoryCircular:
                Button(intent: LogOccurrenceIntent(tracker: .init(tracker))) {
                    ZStack {
                        AccessoryWidgetBackground()
                        VStack(spacing: 0) {
                            Image(systemName: tracker.symbol).font(.caption)
                            Text("\(tracker.count)").font(.headline).minimumScaleFactor(0.5)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Log \(tracker.name)"))
            case .accessoryRectangular:
                Button(intent: LogOccurrenceIntent(tracker: .init(tracker))) {
                    VStack(alignment: .leading) {
                        Label(tracker.name, systemImage: tracker.symbol).font(.headline).lineLimit(1)
                        Text("\(tracker.count)x · \(tracker.lastText(at: entry.date))").font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            default:
                VStack(alignment: .leading, spacing: 2) {
                    Label(tracker.name, systemImage: tracker.symbol).font(.subheadline.bold()).lineLimit(1)
                    Text("\(tracker.count)")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.5)
                        .contentTransition(.numericText())
                    Text(tracker.lastText(at: entry.date)).font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Button(intent: LogOccurrenceIntent(tracker: .init(tracker))) {
                        Label("Log", systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel(Text("Log \(tracker.name)"))
                }
            }
        } else {
            NoTrackersView()
        }
    }
}

// MARK: - Favorites (Home Screen)

struct FavoritesProvider: TimelineProvider {
    func placeholder(in context: Context) -> TrackersEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (TrackersEntry) -> Void) {
        let trackers = trackers
        completion(context.isPreview && trackers.isEmpty ? .sample : TrackersEntry(date: Date(), trackers: trackers))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TrackersEntry>) -> Void) {
        completion(TrackersEntry.timeline(trackers))
    }

    /// The app saves the favorites first
    private var trackers: [QuickLogTracker] { Array((QuickLogStore.shared?.trackers ?? []).prefix(3)) }
}

struct FavoritesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FavoritesWidget", provider: FavoritesProvider()) { entry in
            FavoritesWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Favorites")
        .description("Log your favorites with a tap.")
        .supportedFamilies([.systemMedium])
    }
}

struct FavoritesWidgetView: View {
    let entry: TrackersEntry

    var body: some View {
        if entry.trackers.isEmpty {
            NoTrackersView()
        } else {
            VStack(spacing: 6) {
                ForEach(entry.trackers) { tracker in
                    HStack {
                        Image(systemName: tracker.symbol).frame(width: 24).foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(tracker.name).font(.subheadline.bold()).lineLimit(1)
                            Text(tracker.lastText(at: entry.date)).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(tracker.count)").font(.headline).contentTransition(.numericText())
                        Button(intent: LogOccurrenceIntent(tracker: .init(tracker))) {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel(Text("Log \(tracker.name)"))
                    }
                }
            }
        }
    }
}

struct NoTrackersView: View {
    var body: some View {
        Text("Open HitHappens to choose a tracker.")
            .font(.caption)
            .multilineTextAlignment(.center)
    }
}

// MARK: - Control Center, Lock Screen and Action button

struct SelectControlTrackerIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Tracker"

    @Parameter(title: "Tracker")
    var tracker: QuickLogTrackerEntity?
}

struct QuickLogControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "QuickLogControl", intent: SelectControlTrackerIntent.self) { configuration in
            ControlWidgetButton(action: LogOccurrenceIntent(tracker: configuration.tracker)) {
                if let tracker = configuration.tracker {
                    Label(tracker.name, systemImage: tracker.symbol)
                } else {
                    Label("Log event", systemImage: "plus.circle")
                }
            }
        }
        .displayName("Log event")
        .description("Logs a tracker without opening the app.")
        .promptsForUserConfiguration()
    }
}

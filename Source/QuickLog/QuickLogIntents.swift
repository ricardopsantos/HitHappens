//
//  QuickLogIntents.swift
//  HitHappens
//
//  Compiled on the app AND on the widget extension. Must not import the app frameworks.
//

import AppIntents
import Foundation
import WidgetKit

struct QuickLogTrackerEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Tracker"
    static let defaultQuery = QuickLogTrackerQuery()

    let id: String
    let name: String
    let symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }

    init(_ tracker: QuickLogTracker) {
        self.id = tracker.id
        self.name = tracker.name
        self.symbol = tracker.symbol
    }
}

struct QuickLogTrackerQuery: EntityStringQuery {
    private var all: [QuickLogTrackerEntity] {
        (QuickLogStore.shared?.trackers ?? []).map(QuickLogTrackerEntity.init)
    }

    func entities(for identifiers: [String]) async throws -> [QuickLogTrackerEntity] {
        all.filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [QuickLogTrackerEntity] {
        all.filter { $0.name.localizedStandardContains(string) }
    }

    func suggestedEntities() async throws -> [QuickLogTrackerEntity] {
        all
    }
}

enum QuickLogError: Error, CustomLocalizedStringResourceConvertible {
    case unavailable
    case trackerNotFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .unavailable: "Open HitHappens once and try again."
        case .trackerNotFound: "That tracker no longer exists."
        }
    }
}

/// Used by the widgets, Siri, Shortcuts, Control Center and the Action button
struct LogOccurrenceIntent: AppIntent {
    static let title: LocalizedStringResource = "Log event"
    static let description = IntentDescription("Adds an event to a tracker, without opening the app.")
    static let openAppWhenRun = false

    @Parameter(title: "Tracker")
    var tracker: QuickLogTrackerEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$tracker)")
    }

    init() {}

    init(tracker: QuickLogTrackerEntity?) {
        if let tracker {
            self.tracker = tracker
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let store = QuickLogStore.shared else { throw QuickLogError.unavailable }
        guard store.trackers.contains(where: { $0.id == tracker.id }) else { throw QuickLogError.trackerNotFound }
        try store.addPending(trackerId: tracker.id)
        // If the app is running it imports the log now, otherwise when it starts
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(QuickLogStore.pendingLogNotification as CFString),
            nil, nil, true
        )
        WidgetCenter.shared.reloadAllTimelines()
        return .result(dialog: "Logged \(tracker.name)")
    }
}

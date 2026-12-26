//
//  QuickLogStore.swift
//  HitHappens
//
//  Compiled on the app AND on the widget extension. Must not import the app frameworks.
//

import Foundation

/// What the widget, Siri and Control Center know about a tracker
struct QuickLogTracker: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let name: String
    let symbol: String
    var count: Int
    var lastDate: Date?
}

/// A log made outside the app, waiting for the app to import it
struct QuickLogPending: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let trackerId: String
    let date: Date
}

/**
 Bridge between the app and the widget extension, using files on the App Group.

 The database stays only on the app: the app writes a snapshot of the trackers, the extension writes one file per
 log, and the app imports (and deletes) those files. So there are never two processes writing on the same file.
 */
struct QuickLogStore: Sendable {
    static let appGroup = "group.com.hit.happens.app.id"
    static let pendingLogNotification = "com.hit.happens.app.id.quicklog.pending"

    static var shared: QuickLogStore? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            .map { QuickLogStore(directory: $0.appendingPathComponent("QuickLog", isDirectory: true)) }
    }

    let directory: URL
    private var snapshotURL: URL { directory.appendingPathComponent("trackers.json") }
    private var pendingDirectory: URL { directory.appendingPathComponent("pending", isDirectory: true) }

    // MARK: - Snapshot (written by the app)

    /// Returns true if the content changed
    @discardableResult
    func save(trackers: [QuickLogTracker]) throws -> Bool {
        guard trackers != savedTrackers else { return false }
        try write(JSONEncoder().encode(trackers), on: snapshotURL)
        return true
    }

    private var savedTrackers: [QuickLogTracker]? {
        guard let data = try? Data(contentsOf: snapshotURL) else { return nil }
        return try? JSONDecoder().decode([QuickLogTracker].self, from: data)
    }

    /// Trackers with the logs not yet imported by the app already counted
    var trackers: [QuickLogTracker] { savedTrackers(adding: pendingLogs) }

    private func savedTrackers(adding logs: [QuickLogPending]) -> [QuickLogTracker] {
        let pending = Dictionary(grouping: logs, by: \.trackerId)
        return (savedTrackers ?? []).map { tracker in
            guard let logs = pending[tracker.id] else { return tracker }
            var result = tracker
            result.count += logs.count
            result.lastDate = (logs.map(\.date) + [tracker.lastDate].compactMap { $0 }).max()
            return result
        }
    }

    // MARK: - Pending logs (written outside the app)

    func addPending(trackerId: String, date: Date = Date()) throws {
        let log = QuickLogPending(id: UUID().uuidString, trackerId: trackerId, date: date)
        try write(JSONEncoder().encode(log), on: url(of: log))
    }

    var pendingLogs: [QuickLogPending] {
        let files = (try? FileManager.default.contentsOfDirectory(at: pendingDirectory, includingPropertiesForKeys: nil)) ?? []
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(QuickLogPending.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date < $1.date }
    }

    /// Call after the logs are on the database. The snapshot is updated before the files are removed: the widget is
    /// drawn right after a tap, and without this it would display the old value.
    func finishImport(of logs: [QuickLogPending]) throws {
        try save(trackers: savedTrackers(adding: logs))
        for log in logs {
            try FileManager.default.removeItem(at: url(of: log))
        }
    }

    private func url(of log: QuickLogPending) -> URL {
        pendingDirectory.appendingPathComponent("\(log.id).json")
    }

    private func write(_ data: Data, on url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Lock Screen widgets and controls must be able to use the files while the device is locked
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

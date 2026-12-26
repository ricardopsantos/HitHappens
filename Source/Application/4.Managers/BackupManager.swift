//
//  BackupManager.swift
//  HitHappens
//

import Foundation
//
import Common
import Domain

/// Format of the backup file. It is on the users' files: don't rename or remove fields, and change `currentVersion` if it changes
struct BackupFile: Codable, Equatable {
    static let currentVersion = 1

    struct Tracker: Codable, Equatable {
        let id: String
        let name: String
        let info: String
        let archived: Bool
        let favorite: Bool
        let locationRelevant: Bool
        let category: Int
        let sound: String
        let events: [Event]
    }

    struct Event: Codable, Equatable {
        let date: Date
        let note: String
        let address: String
        let latitude: Double
        let longitude: Double
    }

    let version: Int
    let exportedAt: Date
    let trackers: [Tracker]
}

enum BackupError: LocalizedError {
    case invalidFile
    case newerVersion

    var errorDescription: String? {
        switch self {
        case .invalidFile: "This file is not a HitHappens backup.".localizedMissing
        case .newerVersion: "This backup was made by a newer version of HitHappens. Please update the app.".localizedMissing
        }
    }
}

struct BackupManager {
    struct RestoreResult: Equatable {
        var trackers = 0
        var events = 0
    }

    let repository: DataBaseRepositoryProtocol

    // MARK: - Export

    static func json(_ trackers: [Model.TrackedEntity], now: Date = Date()) throws -> Data {
        let file = BackupFile(
            version: BackupFile.currentVersion,
            exportedAt: now,
            trackers: trackers.sorted { $0.name < $1.name }.map { tracker in
                .init(
                    id: tracker.id,
                    name: tracker.name,
                    info: tracker.info,
                    archived: tracker.archived,
                    favorite: tracker.favorite,
                    locationRelevant: tracker.locationRelevant,
                    category: tracker.category.rawValue,
                    sound: tracker.sound.rawValue,
                    events: (tracker.cascadeEvents ?? []).sorted { $0.recordDate < $1.recordDate }.map {
                        .init(date: $0.recordDate, note: $0.note, address: $0.addressMin, latitude: $0.latitude, longitude: $0.longitude)
                    }
                )
            }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(isoFormatter.string(from: date))
        }
        return try encoder.encode(file)
    }

    /// One line per event
    static func csv(_ trackers: [Model.TrackedEntity]) -> Data {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines = ["Tracker,Category,Date,Note,Address,Latitude,Longitude"]
        for tracker in trackers.sorted(by: { $0.name < $1.name }) {
            for event in (tracker.cascadeEvents ?? []).sorted(by: { $0.recordDate < $1.recordDate }) {
                let haveLocation = event.latitude != 0 || event.longitude != 0
                lines.append([
                    tracker.name,
                    tracker.category.localized,
                    formatter.string(from: event.recordDate),
                    event.note,
                    event.addressMin,
                    haveLocation ? "\(event.latitude)" : "",
                    haveLocation ? "\(event.longitude)" : ""
                ].map(csvField).joined(separator: ","))
            }
        }
        // Without the BOM, Excel displays the accents wrong
        return Data(("\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n").utf8)
    }

    private static func csvField(_ value: String) -> String {
        let needsQuotes = value.unicodeScalars.contains { ",\"\r\n".unicodeScalars.contains($0) }
        return needsQuotes ? "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : value
    }

    // MARK: - Restore

    static func decode(_ data: Data) throws -> BackupFile {
        struct Header: Decodable { let version: Int }
        guard let header = try? JSONDecoder().decode(Header.self, from: data) else { throw BackupError.invalidFile }
        guard header.version <= BackupFile.currentVersion else { throw BackupError.newerVersion }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            guard let date = isoFormatter.date(from: text) else { throw BackupError.invalidFile }
            return date
        }
        guard let file = try? decoder.decode(BackupFile.self, from: data) else { throw BackupError.invalidFile }
        return file
    }

    /// Only adds what is missing. Never changes or deletes what the user already has, so it is safe to repeat.
    @MainActor
    func restore(_ data: Data) throws -> RestoreResult {
        let file = try Self.decode(data)
        var available = repository.trackedEntityGetAll(favorite: nil, archived: nil, cascade: true)
        var result = RestoreResult()

        // The ids change when a tracker is restored on another device, so the name is the second option.
        // All the ids first: otherwise a tracker could take, by name, the one that belongs to another id
        var matches: [Int: Model.TrackedEntity] = [:]
        for (index, tracker) in file.trackers.enumerated() {
            if let position = available.firstIndex(where: { $0.id == tracker.id }) {
                matches[index] = available.remove(at: position)
            }
        }
        for (index, tracker) in file.trackers.enumerated() where matches[index] == nil {
            if let position = available.firstIndex(where: {
                $0.name.caseInsensitiveCompare(tracker.name) == .orderedSame && $0.category.rawValue == tracker.category
            }) {
                matches[index] = available.remove(at: position)
            }
        }

        for (index, tracker) in file.trackers.enumerated() {
            let events = tracker.events.map {
                Model.TrackedLog(
                    latitude: $0.latitude, longitude: $0.longitude, addressMin: $0.address, note: $0.note, recordDate: $0.date
                )
            }
            if var existing = matches[index] {
                let current = existing.cascadeEvents ?? []
                let known = Set(current.map(Self.milliseconds))
                let missing = events.filter {
                    let value = Self.milliseconds($0)
                    return known.isDisjoint(with: [value - 1, value, value + 1]) // The file rounds the dates
                }
                guard !missing.isEmpty else { continue }
                existing.cascadeEvents = current + missing
                repository.trackedEntityUpdate(trackedEntity: existing)
                result.events += missing.count
            } else {
                repository.trackedEntityInsert(trackedEntity: .init(
                    id: "",
                    name: tracker.name,
                    info: tracker.info,
                    archived: tracker.archived,
                    favorite: tracker.favorite,
                    locationRelevant: tracker.locationRelevant,
                    category: .init(rawValue: tracker.category) ?? .none,
                    sound: .init(rawValue: tracker.sound) ?? .none,
                    cascadeEvents: events
                ))
                result.trackers += 1
                result.events += events.count
            }
        }
        return result
    }

    private static func milliseconds(_ log: Model.TrackedLog) -> Int64 {
        Int64((log.recordDate.timeIntervalSince1970 * 1000).rounded())
    }

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

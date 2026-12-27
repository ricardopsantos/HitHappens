//
//  TrackersObserver.swift
//  HitHappens
//

import Foundation
import UIKit
import WidgetKit
//
import Common
import Domain
import DevTools

/// Keeps the outside of the app (widgets, Siri, reminders) in line with the database, and imports what was logged there
@MainActor
final class TrackersObserver {
    static let shared = TrackersObserver()
    private init() {}

    private let cancelBag = CancelBag()
    private var repository: DataBaseRepositoryProtocol?
    private var refreshTask: Task<Void, Never>?

    func start(repository: DataBaseRepositoryProtocol) {
        guard self.repository == nil else { return }
        self.repository = repository

        repository.output([]).sink { [weak self] _ in
            Task { @MainActor in self?.scheduleRefresh() }
        }.store(in: cancelBag)

        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification).sink { [weak self] _ in
            Task { @MainActor in
                self?.importPendingLogs()
                self?.scheduleRefresh()
            }
        }.store(in: cancelBag)

        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), nil,
            { _, _, _, _, _ in
                Task { @MainActor in TrackersObserver.shared.importPendingLogs() }
            },
            QuickLogStore.pendingLogNotification as CFString, nil, .deliverImmediately
        )

        importPendingLogs()
        scheduleRefresh()
    }

    private func importPendingLogs() {
        guard let repository, let store = QuickLogStore.shared else { return }
        if Self.importPendingLogs(from: store, into: repository) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// One change on the database sends several events, and an import many more
    private func scheduleRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    private func refresh() async {
        guard let repository else { return }
        let trackers = await repository.trackedEntityGetAll(favorite: nil, archived: false, cascade: true)
        guard !Task.isCancelled else { return }
        do {
            if try QuickLogStore.shared?.save(trackers: Self.quickLogTrackers(trackers)) ?? false {
                WidgetCenter.shared.reloadAllTimelines()
                HitHappensShortcuts.updateAppShortcutParameters()
            }
        } catch {
            DevTools.Log.error("Failed to update the widget: \(error)", .business)
        }
        await OverdueRemindersManager.shared.refresh(trackers: trackers)
    }
}

extension TrackersObserver {
    /// Favorites first, because the favorites widget displays the first ones
    static func quickLogTrackers(_ trackers: [Model.TrackedEntity]) -> [QuickLogTracker] {
        trackers
            .sorted {
                $0.favorite == $1.favorite ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : $0.favorite
            }
            .map {
                QuickLogTracker(
                    id: $0.id,
                    name: $0.name,
                    symbol: $0.category.systemImageName.isEmpty ? "number" : $0.category.systemImageName,
                    count: $0.cascadeEvents?.count ?? 0,
                    lastDate: $0.cascadeEvents?.map(\.recordDate).max()
                )
            }
    }

    /// Returns true if something was imported
    @discardableResult
    static func importPendingLogs(from store: QuickLogStore, into repository: DataBaseRepositoryProtocol) -> Bool {
        let pendingLogs = store.pendingLogs
        guard !pendingLogs.isEmpty else { return false }
        for pending in pendingLogs {
            let logs = repository.trackedLogGet(trackedEntityId: pending.trackerId, cascade: false)
            // Already there if the app was closed after the insert and before the file was removed
            let imported = logs.contains { abs($0.recordDate.timeIntervalSince(pending.date)) < 0.001 }
            if !imported {
                repository.trackedLogInsertOrUpdate(
                    trackedLog: .init(latitude: 0, longitude: 0, addressMin: "", note: "", recordDate: pending.date),
                    trackedEntityId: pending.trackerId
                )
            }
        }
        do {
            try store.finishImport(of: pendingLogs)
        } catch {
            DevTools.Log.error("Failed to finish the import: \(error)", .business)
        }
        return true
    }
}

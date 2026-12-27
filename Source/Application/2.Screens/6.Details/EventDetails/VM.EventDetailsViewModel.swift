//
//  EventDetailsViewModel.swift
//  Common
//
//  Created by Ricardo Santos on 22/08/24.
//

import Foundation
import SwiftUI
//
import Domain
import Common
import Core
import DesignSystem
import DevTools

//
// MARK: - Model
//

public struct CascadeEventListItem: Equatable, Hashable, Sendable {
    let id: String
    let title: String
    let value: String
    init(id: String, title: String, value: String) {
        self.title = title
        self.value = value
        self.id = id
    }
}

public struct EventDetailsModel: Equatable, Hashable, Sendable {
    let event: Model.TrackedEntity
    init(event: Model.TrackedEntity) {
        self.event = event
    }
}

//
// MARK: - ViewModel (Extensions)
//

extension EventDetailsViewModel {
    // Confirmation is reserved for destructive actions; saving is
    // non-destructive (re-editable) and applies immediately.
    enum ConfirmationSheet {
        case delete
        case resetOccurrences
        var title: String {
            "Alert".localizedMissing
        }

        var subTitle: String {
            switch self {
            case .delete:
                "Are you sure you want to delete this \(AppConstants.entityNameSingle.lowercased())? All the \(AppConstants.entityOccurrenceNamePlural1.lowercased()) associated to it will be deleted!"
                    .localizedMissing
            case .resetOccurrences:
                "Are you sure you want to reset the counter?".localizedMissing
            }
        }
    }
}

extension EventDetailsViewModel {
    enum Actions {
        case didAppear
        case didDisappear
        case reload
        case userDidChangedArchived(value: Bool)
        case usedDidTappedLogEvent(trackedLogId: String)
        case handleConfirmation
        case addNewLog
        case addPastLog(date: Date)
        case resetAllOccurrences(confirmed: Bool)
        case deleteEvent(confirmed: Bool)
        case saveEvent
    }

    struct Dependencies {
        let model: EventDetailsModel?
        let onPerformRouteBack: () -> Void
        let onShouldDisplayTrackedLog: (Model.TrackedLog) -> Void
        let dataBaseRepository: DataBaseRepositoryProtocol
        let presentationStyle: ViewPresentationStyle
    }
}

//
// MARK: - ViewModel
//
@Observable
class EventDetailsViewModel: BaseViewModel {
    // MARK: - Usage/Auxiliar Attributes
    var trackedEntity: Model.TrackedEntity?
    var isNewEvent: Bool = false
    var trackedEntityUpdated: Date?
    private(set) var logs: [CascadeEventListItem]?
    var id: String = ""
    private let cancelBag = CancelBag()
    private let dataBaseRepository: DataBaseRepositoryProtocol?
    private let onPerformRouteBack: () -> Void
    private let onShouldDisplayTrackedLog: (Model.TrackedLog) -> Void
    var confirmationSheetType: ConfirmationSheet?
    private let screenID = UUID().uuidString // Because several equal screens can be loaded at same time
    public init(dependencies: Dependencies) {
        self.dataBaseRepository = dependencies.dataBaseRepository
        self.trackedEntity = dependencies.model?.event
        self.onPerformRouteBack = dependencies.onPerformRouteBack
        self.onShouldDisplayTrackedLog = dependencies.onShouldDisplayTrackedLog
        super.init()
        startListeningEvents()
    }

    func send(_ action: Actions) {
        switch action {
        case .didAppear:
            guard let unwrapped = trackedEntity else {
                isNewEvent = true
                trackedEntity = .new
                return
            }
            isNewEvent = false
            updateUI(event: unwrapped)
            send(.reload) // Always reload on appear
        case .didDisappear: ()
        case .reload:
            guard let unwrapped = trackedEntity else {
                return
            }
            Task { [weak self] in
                guard let self = self else { return }
                if let record = dataBaseRepository?.trackedEntityGet(
                    trackedEntityId: unwrapped.id, cascade: true) {
                    updateUI(event: record)
                }
            }

        case .userDidChangedArchived(value: let value):
            displayTip("")
            if isNewEvent {
                trackedEntity?.archived = value
            } else {
                Task { [weak self] in
                    guard let self = self, var trackedEntity = trackedEntity,
                          value != trackedEntity.archived else { return }
                    trackedEntity.archived = value
                    if value {
                        // archived cant be favorite
                        trackedEntity.favorite = false
                    }
                    trackedEntity.cascadeEvents = nil // So it does not update cascade events
                    dataBaseRepository?.trackedEntityUpdate(
                        trackedEntity: trackedEntity)
                    if value {
                        displayTip("On the \(AppConstants.entityNamePlural) list, this event will now appear on the last section".localizedMissing)
                    }
                }
            }

        case .usedDidTappedLogEvent(trackedLogId: let trackedLogId):
            displayTip("")
            Task { [weak self] in
                guard let self = self else { return }
                if let trackedLog = dataBaseRepository?.trackedLogGet(trackedLogId: trackedLogId, cascade: true) {
                    onShouldDisplayTrackedLog(trackedLog)
                }
            }

        case .addPastLog(date: let date):
            displayTip("")
            guard let trackedEntityId = trackedEntity?.id, !trackedEntityId.isEmpty else { return }
            insertTrackedLog(
                trackedEntityId: trackedEntityId,
                locationRelevant: false,
                date: date,
                using: dataBaseRepository
            )
        case .addNewLog:
            displayTip("")
            Task { [weak self] in
                guard let self = self else { return }
                let trackedEntityId = trackedEntity?.id ?? ""
                guard !trackedEntityId.isEmpty else {
                    DevTools.Log.error("Invalid trackedEntityId", .business)
                    return
                }
                insertTrackedLog(
                    trackedEntityId: trackedEntityId,
                    locationRelevant: trackedEntity?.locationRelevant ?? false,
                    using: dataBaseRepository
                )
            }
        case .handleConfirmation:
            displayTip("")
            switch confirmationSheetType {
            case .delete:
                send(.deleteEvent(confirmed: true))
            case .resetOccurrences:
                send(.resetAllOccurrences(confirmed: true))
            case nil:
        let errorMessage = "No bottom sheet found"
                alertModel = .init(type: .error, message: errorMessage)
                errorsManager.handleError(message: "\(Self.self).\(action)", error: nil)
            }

        case .deleteEvent(confirmed: let confirmed):
            displayTip("")
            if !confirmed {
                HapticFeedback.notify(.warning)
                confirmationSheetType = .delete
            } else {
                Task { [weak self] in
                    guard let self = self, let trackedEntity = trackedEntity else { return }
                    dataBaseRepository?.trackedEntityDelete(trackedEntity: trackedEntity)
                }
            }
        case .saveEvent:
            Task { [weak self] in
                guard let self = self, var trackedEntity = trackedEntity else { return }
                trackedEntity.cascadeEvents = nil // So it does not update cascade events
                if let trackedEntityId = dataBaseRepository?.trackedEntityInsertOrUpdate(trackedEntity: trackedEntity) {
                    self.isNewEvent = false
                    self.trackedEntity = dataBaseRepository?.trackedEntityGet(trackedEntityId: trackedEntityId, cascade: true)
                    HapticFeedback.notify(.success)
                }
            }
        case .resetAllOccurrences(confirmed: let confirmed):
            if !confirmed {
                HapticFeedback.notify(.warning)
                confirmationSheetType = .resetOccurrences
            } else {
                Task { [weak self] in
                    guard let self = self, var trackedEntity = trackedEntity else { return }
                    trackedEntity.cascadeEvents = [] // This will delete all events on the save
                    if let trackedEntityId = dataBaseRepository?.trackedEntityInsertOrUpdate(trackedEntity: trackedEntity) {
                        self.isNewEvent = false
                        self.confirmationSheetType = nil
                        self.trackedEntity = dataBaseRepository?.trackedEntityGet(trackedEntityId: trackedEntityId, cascade: true)
                    }
                }
            } }
    }
}

//
// MARK: - Auxiliar
//

fileprivate extension EventDetailsViewModel {
    func updateUI(event model: Model.TrackedEntity) {
        Common.ExecutionControlManager.debounce(operationId: "\(Self.self)|\(#function).\(screenID)") { [weak self] in
            guard let self = self else { return }
            let count = model.cascadeEvents?.count ?? 0
            let newLogs: [CascadeEventListItem]? = model.cascadeEvents?
                .sorted(by: { $0.recordDate > $1.recordDate })
                .enumerated()
                .map { index, event in
                    .init(
                        id: event.id,
                        title: "\(count - index). \(event.localizedListItemTitleV1)",
                        value: event.localizedListItemValueV1)
                }
            // Equality guards: only touch observed state (and the updated
            // timestamp that drives the view's state-copy sync) on real change.
            let changed = newLogs != self.logs || model != self.trackedEntity
            guard changed else { return }
            if newLogs != self.logs {
                self.logs = newLogs
            }
            if model != self.trackedEntity {
                self.trackedEntity = model
            }
            self.trackedEntityUpdated = Date()
        }
    }

    func startListeningEvents() {
        dataBaseRepository?.output([]).sink { [weak self] some in
            guard let screenID = self?.screenID else { return }
            switch some {
            case .generic(let some):
                switch some {
                case .databaseReloaded: ()
                case .databaseDidInsertedContentOn(let table, let id):
                    // New record added
                    if table == "\(CDataTrackedLog.self)" {
                        if let trackedEntity = self?.dataBaseRepository?.trackedLogGet(trackedLogId: id, cascade: true) {
                            Common_Utils.delay(Common.Constants.defaultAnimationsTime) { [weak self] in
                                // Small delay so that the UI counter animation is viewed
                                self?.alertModel = .init(
                                    type: .success,
                                    location: .bottom,
                                    message: "\(AppConstants.entityOccurrenceSingle) tracked!\nTap for edit/add details.".localizedMissing,
                                    onUserTapGesture: { [weak self] in
                                        self?.onShouldDisplayTrackedLog(trackedEntity)
                                    })
                            }
                        }
                    }
                case .databaseDidUpdatedContentOn: break
                case .databaseDidDeletedContentOn(let table, _):
                    // Record deleted! Route back
                    if table == "\(CDataTrackedEntity.self)" {
                        Common.ExecutionControlManager.debounce(operationId: "\(Self.self)\(#function).deleted.\(screenID)") { [weak self] in
                            // Fires for any deleted entity: only leave if the one on screen is gone
                            guard let self = self, let id = trackedEntity?.id, !id.isEmpty,
                                  dataBaseRepository?.trackedEntityGet(trackedEntityId: id, cascade: false) == nil else { return }
                            onPerformRouteBack()
                        }
                    }
                case .databaseDidChangedContentItemOn: ()
                case .databaseDidFinishChangeContentItemsOn:
                    // Data changed. Reload!
                    Common.ExecutionControlManager.debounce(operationId: "\(Self.self)\(#function).\(screenID)") { [weak self] in
                        self?.send(.reload)
                    }
                }
            }
        }.store(in: cancelBag)
    }
}

//
// MARK: - Preview
//

#if canImport(SwiftUI) && DEBUG
#Preview {
    EventDetailsViewCoordinator(
        presentationStyle: .fullScreenCover, model: .init(event: .random(cascadeEvents: [.random])))
        .environment(ConfigurationViewModel.defaultForPreviews)
        .environmentObject(RouterViewModel())
}
#endif

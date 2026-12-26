//
//  Created by Ricardo Santos on 26/12/2026.
//  Copyright © 2024 - 2019 Ricardo Santos. All rights reserved.
//

/// @testable import comes from the ´PRODUCT_NAME´ on __.xcconfig__ file

@testable import HitHappens_Dev

import XCTest
//
import Common
import Domain
import Core
import DesignSystem

/// One test per bug fixed on 2.0.x
@MainActor
final class ViewModelsRegressionTests: XCTestCase {
    private var repository: DataBaseRepositoryProtocol { DependenciesManager.Repository.dataBaseRepository }

    override func setUp() async throws {
        try await super.setUp()
        repository.trackedEntityDeleteAll()
    }

    override func tearDown() async throws {
        repository.trackedEntityDeleteAll()
        try await super.tearDown()
    }
}

//
// MARK: - Occurrence details
//

extension ViewModelsRegressionTests {
    func test_logDetails_editingAllFieldsTogetherSavesAllOfThem() throws {
        let log = try insertLogs(dates: [Date()])[0]
        let viewModel = makeLogDetails(log)
        let newDate = Date(timeIntervalSince1970: 1_700_000_000)

        viewModel.send(.userDidChangedLocation(address: "New address", latitude: 5, longitude: 6))
        viewModel.send(.userDidChangedDate(value: newDate))
        viewModel.send(.userDidChangedNote(value: "New note"))

        assertEventually(timeout: timeout) { self.stored(log)?.note == "New note" }
        XCTAssertEqual(stored(log)?.recordDate, newDate)
        XCTAssertEqual(stored(log)?.addressMin, "New address")
        XCTAssertEqual(stored(log)?.latitude, 5)
        XCTAssertEqual(stored(log)?.longitude, 6)
    }

    func test_logDetails_staysOpenWhenAnotherLogIsDeleted() async throws {
        let logs = try insertLogs(dates: [Date(), Date()])
        var routeBackCount = 0
        let viewModel = makeLogDetails(logs[0]) { routeBackCount += 1 }

        repository.trackedLogDelete(trackedLogId: logs[1].id)
        await settle()
        XCTAssertEqual(routeBackCount, 0)

        repository.trackedLogDelete(trackedLogId: logs[0].id)
        await settle()
        XCTAssertEqual(routeBackCount, 1)
        _ = viewModel
    }

    func test_logDetails_closesWhenItsEventIsDeleted() async throws {
        let log = try insertLogs(dates: [Date()])[0]
        var routeBackCount = 0
        let viewModel = makeLogDetails(log) { routeBackCount += 1 }

        repository.trackedEntityDelete(trackedEntityId: log.cascadeEntity?.id ?? "")
        await settle()
        XCTAssertEqual(routeBackCount, 1)
        _ = viewModel
    }
}

//
// MARK: - Event details
//

extension ViewModelsRegressionTests {
    func test_eventDetails_staysOpenWhenAnotherEventIsDeleted() async throws {
        let id = repository.trackedEntityInsert(trackedEntity: .random(cascadeEvents: []))
        let otherId = repository.trackedEntityInsert(trackedEntity: .random(cascadeEvents: []))
        let entity = try XCTUnwrap(repository.trackedEntityGet(trackedEntityId: id, cascade: true))
        var routeBackCount = 0
        let viewModel = EventDetailsViewModel(dependencies: .init(
            model: .init(event: entity),
            onPerformRouteBack: { routeBackCount += 1 },
            onShouldDisplayTrackedLog: { _ in },
            dataBaseRepository: repository,
            presentationStyle: .navigation
        ))

        repository.trackedEntityDelete(trackedEntityId: otherId)
        await settle()
        XCTAssertEqual(routeBackCount, 0)

        repository.trackedEntityDelete(trackedEntityId: id)
        await settle()
        XCTAssertEqual(routeBackCount, 1)
        _ = viewModel
    }
}

//
// MARK: - Calendar
//

extension ViewModelsRegressionTests {
    func test_calendar_reappearingKeepsTheMonthOnScreen() throws {
        let otherMonth = Date().add(month: -2)
        try insertLogs(dates: [otherMonth])
        let viewModel = makeCalendar(month: otherMonth)

        viewModel.send(.didAppear)
        assertEventually(timeout: timeout) { viewModel.logs?.count == 1 }
        XCTAssertEqual(viewModel.eventsForDay.count, 1)
    }

    func test_calendar_reappearingKeepsTheSelectedDay() throws {
        let month = try XCTUnwrap(Date().add(month: -2).beginningOfMonth)
        let day = month.add(days: 4)
        try insertLogs(dates: [day.add(hours: 1), day.add(hours: 2), month.add(days: 10)])
        let viewModel = makeCalendar(month: month)
        viewModel.selectedDay = day

        viewModel.send(.didAppear)
        assertEventually(timeout: timeout) { viewModel.logs?.count == 2 }
        XCTAssertEqual(viewModel.eventsForDay.count, 2, "The dots still cover the full month")
    }
}

//
// MARK: - Onboarding
//

extension ViewModelsRegressionTests {
    private struct FailingAppConfigService: AppConfigServiceProtocol {
        func requestAppConfig(
            _ request: ModelDto.AppConfigRequest,
            cachePolicy: ServiceCachePolicy) async throws -> ModelDto.AppConfigResponse {
            throw AppErrors.noInternet
        }
    }

    func test_onboarding_canBeCompletedWhenTheConfigFails() {
        let viewModel = OnboardingViewModel(dependencies: .init(
            model: .init(), onCompletion: { _ in }, appConfigService: FailingAppConfigService()
        ))

        viewModel.send(action: .didAppear)
        assertEventually(timeout: timeout) { viewModel.loaded }
        XCTAssertEqual(viewModel.onboardingModel.count, 1)
        XCTAssertFalse(viewModel.onboardingModel.first?.text.isEmpty ?? true)
        XCTAssertNotNil(viewModel.alertModel, "The user is still told about the error")
    }
}

//
// MARK: - Counter
//

extension ViewModelsRegressionTests {
    func test_counter_tapsOnDifferentCountersAreAllHandled() {
        let first = UUID().uuidString
        let second = UUID().uuidString
        var taps: [String] = []
        [first, second, first].forEach { id in
            CounterView.handleTap(counterId: id) { taps.append(id) }
        }
        XCTAssertEqual(taps, [first, second], "Only the repeated tap on the same counter is ignored")
    }
}

//
// MARK: - Auxiliar
//

private extension ViewModelsRegressionTests {
    /// Longer than the debounce used by the view models, for checking that something did NOT happen
    func settle() async {
        try? await Task.sleep(nanoseconds: 500_000_000)
    }

    @discardableResult
    func insertLogs(dates: [Date]) throws -> [Model.TrackedLog] {
        let logs = dates.map {
            Model.TrackedLog(latitude: 1, longitude: 1, addressMin: "Address", note: "Note", recordDate: $0)
        }
        let id = repository.trackedEntityInsert(trackedEntity: .random(cascadeEvents: logs))
        let entity = try XCTUnwrap(repository.trackedEntityGet(trackedEntityId: id, cascade: true))
        return (entity.cascadeEvents ?? []).compactMap {
            repository.trackedLogGet(trackedLogId: $0.id, cascade: true)
        }
    }

    func stored(_ log: Model.TrackedLog) -> Model.TrackedLog? {
        repository.trackedLogGet(trackedLogId: log.id, cascade: true)
    }

    func makeLogDetails(_ log: Model.TrackedLog, onRouteBack: @escaping () -> Void = {}) -> EventLogDetailsViewModel {
        EventLogDetailsViewModel(dependencies: .init(
            model: .init(trackedLog: log),
            onPerformDisplayEntityDetails: nil,
            onPerformRouteBack: onRouteBack,
            dataBaseRepository: repository,
            presentationStyle: .navigation
        ))
    }

    func makeCalendar(month: Date) -> EventsCalendarViewModel {
        let viewModel = EventsCalendarViewModel(dependencies: .init(
            model: .init(), onShouldDisplayTrackedLog: { _ in }, dataBaseRepository: repository
        ))
        viewModel.selectedMonth = month
        return viewModel
    }
}

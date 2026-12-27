//
//  FeaturesTests.swift
//  UnitTests
//
//  Insights, reminders, backup, quick log (widget / Siri), search, events in the past and translations
//

@testable import HitHappens_Dev

import XCTest
import Common
import Domain
import Core

@MainActor
final class FeaturesTests: XCTestCase {
    private var repository: DataBaseRepositoryProtocol { DependenciesManager.Repository.dataBaseRepository }
    private var directory: URL!

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Lisbon")!
        return calendar
    }()

    override func setUp() async throws {
        try await super.setUp()
        repository.trackedEntityDeleteAll()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() async throws {
        repository.trackedEntityDeleteAll()
        try? FileManager.default.removeItem(at: directory)
        try await super.tearDown()
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func tracker(_ name: String, id: String = UUID().uuidString, logs: [Model.TrackedLog] = []) -> Model.TrackedEntity {
        .init(
            id: id,
            name: name,
            info: "",
            archived: false,
            favorite: true,
            locationRelevant: false,
            category: .health,
            sound: .none,
            cascadeEvents: logs
        )
    }

    private func log(_ date: Date, note: String = "", address: String = "") -> Model.TrackedLog {
        .init(latitude: 0, longitude: 0, addressMin: address, note: note, recordDate: date)
    }

    private func stored() -> [Model.TrackedEntity] {
        repository.trackedEntityGetAll(favorite: nil, archived: nil, cascade: true).sorted { $0.name < $1.name }
    }
}

// MARK: - Insights

extension FeaturesTests {
    func test_insights_empty() {
        let insights = Model.TrackerInsights(dates: [], now: date(2026, 6, 15), calendar: calendar)
        XCTAssertNil(insights.daysSinceLast)
        XCTAssertNil(insights.usualIntervalDays)
        XCTAssertFalse(insights.isOverdue)
        XCTAssertNil(insights.overdueReminderDate(calendar: calendar))
    }

    func test_insights_daysSinceLastAreCalendarDays() {
        let insights = Model.TrackerInsights(dates: [date(2026, 6, 14, 23)], now: date(2026, 6, 15, 1), calendar: calendar)
        XCTAssertEqual(insights.daysSinceLast, 1)
    }

    func test_insights_usualIntervalIgnoresOneLongPauseAndEventsOfTheSameDay() {
        let dates = [date(2026, 1, 1), date(2026, 1, 8), date(2026, 1, 8, 20), date(2026, 1, 15), date(2026, 4, 20), date(2026, 4, 27)]
        let insights = Model.TrackerInsights(dates: dates, now: date(2026, 4, 28), calendar: calendar)
        XCTAssertEqual(insights.usualIntervalDays, 7)
        XCTAssertEqual(insights.overdueAfterDays, 9)
    }

    func test_insights_needsEnoughDaysToSayWhatIsUsual() {
        let dates = [date(2026, 1, 1), date(2026, 1, 2), date(2026, 1, 3), date(2026, 1, 3, 15)]
        XCTAssertNil(Model.TrackerInsights(dates: dates, now: date(2026, 1, 4), calendar: calendar).usualIntervalDays)
    }

    func test_insights_comparesWithTheSamePeriodOfPreviousMonth() {
        let dates = [date(2026, 5, 3), date(2026, 5, 10), date(2026, 5, 25), date(2026, 6, 1), date(2026, 6, 30)]
        let insights = Model.TrackerInsights(dates: dates, now: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(insights.countPreviousMonthSamePeriod, 2) // Not the one of the 25th
        XCTAssertEqual(insights.countThisMonth, 1) // Not the one in the future
    }

    func test_insights_overdueAndReminderAcrossDaylightSaving() {
        // The clock changes on 2026-03-29
        let dates = [date(2026, 3, 1), date(2026, 3, 9), date(2026, 3, 17), date(2026, 3, 25)]
        let on = { Model.TrackerInsights(dates: dates, now: $0, calendar: self.calendar) }
        XCTAssertFalse(on(date(2026, 4, 3)).isOverdue)
        XCTAssertTrue(on(date(2026, 4, 4)).isOverdue)
        XCTAssertEqual(on(date(2026, 3, 26)).overdueReminderDate(calendar: calendar), date(2026, 4, 4, 10))
    }

    func test_list_displaysTheLastDate() {
        let last = date(2026, 6, 10)
        let item = tracker("A", logs: [log(date(2026, 6, 1)), log(last), log(date(2026, 6, 5))])
        XCTAssertTrue(item.localizedEventsCount.contains(last.dateMediumTimeShort), item.localizedEventsCount)
    }
}

// MARK: - Reminders

private final class SchedulerSpy: NotificationSchedulerProtocol {
    var allowed = true
    var permissionRequests = 0
    var scheduled: [String: OverdueReminder] = [:]
    var others = ["other"]
    func requestPermission() async -> Bool { permissionRequests += 1; return allowed }
    func pendingIds() async -> [String] { Array(scheduled.keys) + others }
    func add(_ reminder: OverdueReminder) async { scheduled[reminder.id] = reminder }
    func remove(ids: [String]) {
        ids.forEach { scheduled[$0] = nil }
        others.removeAll(where: ids.contains)
    }
}

extension FeaturesTests {
    private func weekly(_ name: String, id: String, last: Date = Date()) -> Model.TrackedEntity {
        tracker(name, id: id, logs: (0...4).map { log(last.addingTimeInterval(-86400 * 7 * Double($0))) })
    }

    func test_reminders_followTheEvents() async {
        var preferences = DependenciesManager.Repository.nonSecureAppPreferences
        let saved = preferences.overdueReminderTrackerIds
        defer { preferences.overdueReminderTrackerIds = saved }
        preferences.overdueReminderTrackerIds = []
        let spy = SchedulerSpy()
        let manager = OverdueRemindersManager(preferences: preferences, scheduler: spy)

        // Nothing is requested or scheduled until the user turns it on
        await manager.refresh(trackers: [weekly("A", id: "a")])
        XCTAssertTrue(spy.scheduled.isEmpty)
        XCTAssertEqual(spy.permissionRequests, 0)

        let enabled = await manager.enable(tracker: weekly("A", id: "a", last: Date().addingTimeInterval(-86400)))
        XCTAssertTrue(enabled)
        let first = spy.scheduled["overdue.a"]?.date
        XCTAssertNotNil(first)

        await manager.refresh(trackers: [weekly("A", id: "a"), weekly("B", id: "b")])
        XCTAssertEqual(Array(spy.scheduled.keys), ["overdue.a"])
        XCTAssertGreaterThan(spy.scheduled["overdue.a"]!.date, first!)

        // Deleted tracker
        await manager.refresh(trackers: [])
        XCTAssertTrue(spy.scheduled.isEmpty)
        XCTAssertEqual(spy.others, ["other"])
    }

    func test_reminders_staysOffWithoutPermission() async {
        let spy = SchedulerSpy()
        spy.allowed = false
        let manager = OverdueRemindersManager(preferences: DependenciesManager.Repository.nonSecureAppPreferences, scheduler: spy)
        let id = UUID().uuidString
        let enabled = await manager.enable(tracker: weekly("A", id: id))
        XCTAssertFalse(enabled)
        XCTAssertFalse(manager.isEnabled(trackerId: id))
    }

    func test_reminders_notScheduledInThePastOrArchived() {
        XCTAssertNil(OverdueReminder(tracker: weekly("A", id: "a", last: Date().addingTimeInterval(-86400 * 60))))
        var archived = weekly("A", id: "a")
        XCTAssertNotNil(OverdueReminder(tracker: archived))
        archived.archived = true
        XCTAssertNil(OverdueReminder(tracker: archived))
    }
}

// MARK: - Backup

extension FeaturesTests {
    func test_backup_restoresEverythingAfterDeletingAll() throws {
        let logs = [log(Date(timeIntervalSince1970: 1_700_000_000.123456), note: "Olá, \"x\"\n2", address: "Rua 1"), log(date(2026, 1, 2))]
        repository.trackedEntityInsert(trackedEntity: tracker("Coffee", logs: logs))
        repository.trackedEntityInsert(trackedEntity: tracker("Gym"))
        let before = stored()
        let data = try BackupManager.json(before)

        repository.trackedEntityDeleteAll()
        let result = try BackupManager(repository: repository).restore(data)
        XCTAssertEqual(result, .init(trackers: 2, events: 2))
        XCTAssertEqual(stored().map(\.name), ["Coffee", "Gym"])
        let restored = stored()[0]
        XCTAssertEqual(restored.category, .health)
        let event = try XCTUnwrap(restored.cascadeEvents?.first { $0.addressMin == "Rua 1" })
        XCTAssertEqual(event.note, "Olá, \"x\"\n2")
        XCTAssertEqual(event.recordDate.timeIntervalSince1970, 1_700_000_000.123, accuracy: 0.0015)

        // The ids are now others. Repeating must not duplicate anything
        XCTAssertEqual(try BackupManager(repository: repository).restore(data), .init())
        XCTAssertEqual(stored().count, 2)
        XCTAssertEqual(stored()[0].cascadeEvents?.count, 2)
    }

    func test_backup_restoreKeepsWhatTheUserHas() throws {
        let id = repository.trackedEntityInsert(trackedEntity: tracker("Coffee", logs: [log(date(2026, 1, 1)), log(date(2026, 1, 2))]))
        let data = try BackupManager.json(stored())
        // After the backup: renamed, one event deleted and other added
        var current = stored()[0]
        current.name = "Espresso"
        current.cascadeEvents = current.cascadeEvents!.filter { $0.recordDate == date(2026, 1, 1) } + [log(date(2026, 1, 3))]
        repository.trackedEntityUpdate(trackedEntity: current)

        XCTAssertEqual(try BackupManager(repository: repository).restore(data), .init(trackers: 0, events: 1))
        XCTAssertEqual(stored().map(\.name), ["Espresso"])
        XCTAssertEqual(stored()[0].id, id)
        XCTAssertEqual(
            stored()[0].cascadeEvents?.map(\.recordDate).sorted(), [date(2026, 1, 1), date(2026, 1, 2), date(2026, 1, 3)]
        )
    }

    func test_backup_trackersWithTheSameNameAreNotMerged() throws {
        repository.trackedEntityInsert(trackedEntity: tracker("A", logs: [log(date(2026, 1, 1))]))
        repository.trackedEntityInsert(trackedEntity: tracker("A", logs: [log(date(2026, 1, 2))]))
        let data = try BackupManager.json(stored())
        repository.trackedEntityDeleteAll()
        XCTAssertEqual(try BackupManager(repository: repository).restore(data), .init(trackers: 2, events: 2))
        XCTAssertEqual(stored().map { $0.cascadeEvents?.count }, [1, 1])
    }

    func test_backup_refusesOtherFiles() {
        let manager = BackupManager(repository: repository)
        for text in ["", "{}", "[1]", "{\"version\":1}"] {
            XCTAssertThrowsError(try manager.restore(Data(text.utf8))) { XCTAssertEqual($0 as? BackupError, .invalidFile, text) }
        }
        XCTAssertThrowsError(try manager.restore(Data("{\"version\":2}".utf8))) { XCTAssertEqual($0 as? BackupError, .newerVersion) }
        XCTAssertTrue(stored().isEmpty)
    }

    func test_csv_quotesTheSpecialCharacters() throws {
        let data = BackupManager.csv([tracker("A, B", logs: [log(date(2026, 1, 2), note: "say \"hi\"\nbye")])])
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(text.contains("\"A, B\",Health,"), text)
        XCTAssertTrue(text.contains("\"say \"\"hi\"\"\nbye\""), text)
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
    }

    func test_settings_exportWritesTheFile() async throws {
        repository.trackedEntityInsert(trackedEntity: tracker("Coffee", logs: [log(date(2026, 1, 2))]))
        let viewModel = SettingsViewModel(dependencies: .init(
            model: .init(),
            onShouldDisplayPublicCode: { _ in },
            appConfigService: DependenciesManager.Services.appConfigServiceMock,
            nonSecureAppPreferences: DependenciesManager.Repository.nonSecureAppPreferences,
            cloudKitService: CloudKitServiceStub(),
            dataBaseRepository: repository
        ))
        await viewModel.export(.json)
        let url = try XCTUnwrap(viewModel.exportedFile?.url)
        XCTAssertEqual(try BackupManager.decode(Data(contentsOf: url)).trackers.map(\.name), ["Coffee"])

        repository.trackedEntityDeleteAll()
        viewModel.restore(from: .success(url))
        XCTAssertEqual(stored().map(\.name), ["Coffee"])
        XCTAssertEqual(viewModel.alertModel?.type, .success)
    }
}

// MARK: - Widget, Siri

extension FeaturesTests {
    func test_quickLog_pendingLogsCountUntilImportedAndAreImportedOnce() throws {
        let store = QuickLogStore(directory: directory)
        let id = repository.trackedEntityInsert(trackedEntity: tracker("Coffee", logs: [log(date(2026, 1, 1))]))
        XCTAssertTrue(try store.save(trackers: TrackersObserver.quickLogTrackers(stored())))
        XCTAssertFalse(try store.save(trackers: TrackersObserver.quickLogTrackers(stored())))

        let first = date(2026, 1, 2), last = date(2026, 1, 3)
        try store.addPending(trackerId: id, date: last)
        try store.addPending(trackerId: id, date: first)
        try store.addPending(trackerId: "deleted tracker", date: first)
        XCTAssertEqual(store.trackers.first?.count, 3)
        XCTAssertEqual(store.trackers.first?.lastDate, last)

        // Closed after the insert and before the file was removed
        repository.trackedLogInsertOrUpdate(trackedLog: log(first), trackedEntityId: id)

        TrackersObserver.importPendingLogs(from: store, into: repository)
        XCTAssertTrue(store.pendingLogs.isEmpty)
        // The widget can be drawn before the app saves a new snapshot
        XCTAssertEqual(store.trackers.first?.count, 3)
        XCTAssertEqual(store.trackers.first?.lastDate, last)
        XCTAssertEqual(stored()[0].cascadeEvents?.map(\.recordDate).sorted(), [date(2026, 1, 1), first, last])
    }

    func test_quickLog_favoritesFirst() {
        var other = tracker("A")
        other.favorite = false
        XCTAssertEqual(TrackersObserver.quickLogTrackers([other, tracker("C"), tracker("B")]).map(\.name), ["B", "C", "A"])
    }
}

// MARK: - Events in the past, search, first launch, translations

extension FeaturesTests {
    func test_favorites_addPastEvent() {
        let id = repository.trackedEntityInsert(trackedEntity: tracker("Coffee"))
        let viewModel = FavoriteEventsViewModel(dependencies: .init(
            model: .init(),
            onShouldDisplayTrackedLog: { _ in },
            onShouldDisplayTrackedEntity: { _ in },
            onShouldDisplayNewTrackedEntity: {},
            dataBaseRepository: repository
        ))
        viewModel.send(.addPastEvent(trackedEntityId: id, date: date(2026, 1, 1)))
        XCTAssertEqual(stored()[0].cascadeEvents?.map(\.recordDate), [date(2026, 1, 1)])
    }

    func test_search_findsNotesAndPlacesIgnoringAccents() {
        let coffee = tracker("Coffee", logs: [log(date(2026, 1, 1), note: "With João"), log(date(2026, 1, 2), address: "Café Central")])
        let gym = tracker("Gym")
        let search = { EventsListViewModel.search($0, on: [coffee, gym]) }
        XCTAssertEqual(search(" ").trackers, [coffee, gym])
        XCTAssertTrue(search(" ").logs.isEmpty)
        XCTAssertEqual(search("gym").trackers, [gym])
        XCTAssertEqual(search("joao").logs.map(\.note), ["With João"])
        XCTAssertTrue(search("joao").trackers.isEmpty)
        XCTAssertEqual(search("cafe").logs.first?.cascadeEntity?.id, coffee.id)
    }

    func test_firstLaunch_defaultEventsOnlyOnce() {
        let service = AppConfigService(webAPI: DependenciesManager.WebAPI.webAPI, dataBaseRepository: repository)
        let defaults = ModelDto.AppConfigResponse.mock?.hitHappens.defaultEvents ?? []
        XCTAssertFalse(defaults.isEmpty)
        service.seedDefaultEventsIfNeeded(defaults, numberOfLogins: 2)
        XCTAssertTrue(stored().isEmpty)
        service.seedDefaultEventsIfNeeded(defaults, numberOfLogins: 1)
        service.seedDefaultEventsIfNeeded(defaults, numberOfLogins: 1)
        XCTAssertEqual(stored().count, defaults.count)
    }

    func test_translations_spanishIsUsedAndTheValuesMatch() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: "es"))
        let texts = try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
        XCTAssertEqual(texts["Tracker details"], "Detalles del contador")
        // Every category and sound must be translated, and be different from the others: they are found by name
        for names in [HitHappensEventCategory.allCases.map(\.localized), SoundEffect.allCases.map(\.localized)] {
            let translated = names.map { texts[$0] ?? $0 }
            XCTAssertEqual(Set(translated).count, names.count)
        }
        for category in HitHappensEventCategory.allCases {
            XCTAssertNotNil(texts[category.localized], category.localized)
        }
    }
}

private final class CloudKitServiceStub: CloudKitServiceProtocol {
    func fetchAppVersion() async -> Model.AppVersion? { nil }
    func appStarted() {}
    func appDidFinishLaunchingWithOptions() {}
    func applicationDidEnterBackground() {}
}

// MARK: - Navigation

extension FeaturesTests {
    func test_router_screensRemoveThemselvesInAnyOrder() {
        let log = AppScreen.eventLogDetails(model: .init(trackedLog: .random))
        let details = AppScreen.eventDetails(model: .init(event: .random(cascadeEvents: nil)))
        for order in [[log, details], [details, log]] {
            let router = Router()
            router.push(.settings)
            router.push(log)
            router.push(details)
            order.forEach(router.remove)
            router.remove(log) // Already removed: must not remove another
            XCTAssertEqual(router.path, [.settings])
        }
    }
}

// MARK: - Privacy manifests

extension FeaturesTests {
    /// Apple can refuse a build without them. The widget is inside the app, on the PlugIns folder.
    func test_privacyManifests_areOnTheAppAndOnTheWidget() throws {
        let widget = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
            .appendingPathComponent("HitHappensWidget.appex/PrivacyInfo.xcprivacy")
        let app = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        for url in [app, widget] {
            let manifest = try XCTUnwrap(NSDictionary(contentsOf: url), url.lastPathComponent)
            XCTAssertEqual(manifest["NSPrivacyTracking"] as? Bool, false)
            XCTAssertEqual((manifest["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
        }
        let apis = try XCTUnwrap(NSDictionary(contentsOf: app)?["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        XCTAssertEqual(
            apis.compactMap { $0["NSPrivacyAccessedAPIType"] as? String },
            ["NSPrivacyAccessedAPICategoryUserDefaults"]
        )
    }
}

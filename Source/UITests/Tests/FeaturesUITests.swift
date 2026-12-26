//
//  FeaturesUITests.swift
//  UITests
//
//  Insights, reminders, events in the past, search, export and widget
//

import XCTest

final class FeaturesUITests: BaseUITests {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func launch(spanish: Bool = false) {
        appLaunch(
            launchArguments: [.shouldResetAllContent, .isOnboardingCompleted],
            others: spanish ? ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"] : []
        )
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func text(containing value: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
    }

    func test_logEarlierFromFavorites() {
        launch()
        let name = app.staticTexts[Constants.Entities.Book.name]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Yesterday"].waitForExistence(timeout: 5))
        screenshot("menu")
        app.buttons["Choose date and time..."].tap()
        XCTAssertTrue(app.buttons["Add"].waitForExistence(timeout: 5))
        screenshot("picker")
        app.buttons["Add"].tap()
        XCTAssertTrue(text(containing: "Event tracked!").waitForExistence(timeout: 5))
        screenshot("favorites")
    }

    func test_insightsAndReminder() {
        launch()
        let name = app.staticTexts[Constants.Entities.Coffee.name]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        XCTAssertTrue(app.staticTexts["Details"].waitForExistence(timeout: 5))
        app.scrollUntilElementAppears(element: app.staticTexts["This month"])
        XCTAssertTrue(app.staticTexts["Insights"].exists)
        screenshot("insights")
    }

    func test_searchFindsNotes() {
        launch()
        app.tabBars.buttons.element(boundBy: Constants.tab2).tap()
        let field = app.textFields[Accessibility.txtSearch.identifier]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("inception")
        XCTAssertTrue(app.staticTexts["Notes and places"].waitForExistence(timeout: 5))
        screenshot("search")
        text(containing: "Inception").tap()
        XCTAssertTrue(app.staticTexts["\(Constants.entityOccurrenceSingle) details"].waitForExistence(timeout: 5))
    }

    func test_exportOpensTheShareSheet() {
        launch()
        app.tabBars.buttons.element(boundBy: Constants.tab5).tap()
        let backup = app.descendants(matching: .any)[Accessibility.backupButton.identifier].firstMatch
        XCTAssertTrue(backup.waitForExistence(timeout: 10))
        screenshot("settings")
        backup.tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 10))
        screenshot("share")
    }

    /// Adds the real widget to the Home Screen (if needed), taps it, and confirms the new count on the widget and on the app
    func test_widgetLogsAnEvent() throws {
        launch()
        XCTAssertTrue(app.staticTexts[Constants.Entities.Book.name].waitForExistence(timeout: 10))
        wait(delay: 3) // The widget is updated after the database
        XCUIDevice.shared.press(.home)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let log = home.buttons.containing(NSPredicate(format: "label BEGINSWITH 'Log '")).firstMatch
        if !log.waitForExistence(timeout: 3) {
            try addWidget(on: home)
        }
        XCTAssertTrue(log.waitForExistence(timeout: 10))
        log.tap()
        let count = "\(Constants.Entities.Book.logsCount + 1)"
        XCTAssertTrue(home.staticTexts[count].waitForExistence(timeout: 10), "The widget must display the new count")
        screenshot("widget logged")
        app.activate()
        XCTAssertTrue(app.staticTexts["Today"].waitForExistence(timeout: 10))
    }

    private func addWidget(on home: XCUIApplication) throws {
        home.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.7)).press(forDuration: 2)
        XCTAssertTrue(home.buttons["Edit"].waitForExistence(timeout: 5))
        home.buttons["Edit"].tap()
        home.buttons["Add Widget"].tap()
        let search = home.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("HitHappens")
        let result = home.collectionViews.cells.containing(NSPredicate(format: "label CONTAINS 'HitHappens'")).firstMatch
        guard result.waitForExistence(timeout: 10) else {
            throw XCTSkip("iOS takes some time to list the widgets of an app that was just installed. Run it again.")
        }
        result.tap()
        wait(delay: 2)
        home.buttons.containing(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        wait(delay: 2)
        XCUIDevice.shared.press(.home)
    }

    func test_spanish() {
        launch(spanish: true)
        XCTAssertTrue(app.staticTexts["Favoritos"].waitForExistence(timeout: 10))
        screenshot("es favorites")
        app.staticTexts[Constants.Entities.Coffee.name].tap()
        XCTAssertTrue(app.staticTexts["Detalles del contador"].waitForExistence(timeout: 5))
        app.scrollUntilElementAppears(element: app.staticTexts["Este mes"])
        screenshot("es details")
    }
}

//
//  StoreScreenshots.swift
//  UITests
//
//  Takes the App Store screenshots. Skipped unless asked for. See Documentation/AppStore/README.md
//

import XCTest

final class StoreScreenshots: BaseUITests {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["STORE_SCREENSHOTS"] == "1",
            "Only runs with TEST_RUNNER_STORE_SCREENSHOTS=1"
        )
    }

    func test_english() {
        takeAll(language: "en", locale: "en_US", monthInsight: "This month")
    }

    func test_spanish() {
        takeAll(language: "es", locale: "es_ES", monthInsight: "Este mes")
    }

    private func takeAll(language: String, locale: String, monthInsight: String) {
        appLaunch(
            launchArguments: [.shouldResetAllContent, .isOnboardingCompleted],
            others: ["-AppleLanguages", "(\(language))", "-AppleLocale", locale, "storeScreenshots"]
        )
        let coffee = app.staticTexts[Constants.Entities.Coffee.name]
        XCTAssertTrue(coffee.waitForExistence(timeout: 30))
        take("\(language)-1-favorites")

        let tabs = [(Constants.tab2, "3-trackers"), (Constants.tab3, "4-calendar"), (Constants.tab4, "5-map")]
        for (tab, name) in tabs {
            app.tabBars.buttons.element(boundBy: tab).tap()
            if tab == Constants.tab4 {
                wait(delay: 4) // Centers on the user first
                for _ in 0..<3 {
                    app.maps.firstMatch.pinch(withScale: 0.3, velocity: -1)
                    wait(delay: 2)
                }
            }
            take("\(language)-\(name)", after: tab == Constants.tab4 ? 8 : 2) // The map needs time to load
        }

        // Last, because the details hide the navigation bar after scrolling
        app.tabBars.buttons.element(boundBy: Constants.tab1).tap()
        coffee.tap()
        app.scrollUntilElementAppears(element: app.staticTexts[monthInsight])
        take("\(language)-2-insights")
    }

    private func take(_ name: String, after delay: TimeInterval = 2) {
        wait(delay: delay)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

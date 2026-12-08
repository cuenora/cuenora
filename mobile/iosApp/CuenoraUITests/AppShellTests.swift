import XCTest

final class AppShellTests: XCTestCase {
    func testNativeTabsOpenEachDestination() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["destination.home"].waitForExistence(timeout: 5))
        let tabs = app.tabBars.firstMatch
        for (title, id) in [("Accounts", "accounts"), ("Transactions", "transactions"),
                            ("Insights", "insights"), ("Home", "home")] {
            let item = tabs.buttons[title]
            guard item.waitForExistence(timeout: 3) else {
                XCTFail("Missing native tab: \(title)")
                return
            }
            item.tap()
            XCTAssertTrue(item.isSelected)
            XCTAssertTrue(app.staticTexts["destination.\(id)"].waitForExistence(timeout: 3))
        }
    }

    func testAccessibilityTextUsesFullWidthDestinationList() {
        let app = XCUIApplication()
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()

        let home = app.buttons["navigation.home"]
        guard home.waitForExistence(timeout: 5) else {
            XCTFail("Missing full-width destination list")
            return
        }
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        home.tap()
        XCTAssertTrue(app.staticTexts["destination.home"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(home.waitForExistence(timeout: 3))
    }
}

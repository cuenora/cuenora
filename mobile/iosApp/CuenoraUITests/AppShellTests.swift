import XCTest

final class HostSmokeTests: XCTestCase {
    func testHostDisplaysSharedModuleName() {
        let app = XCUIApplication()
        app.launch()

        let name = app.staticTexts["host.sharedModule"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertFalse(name.label.isEmpty)
    }
}

import XCTest

final class AccountsTests: XCTestCase {
    private let everyday = "00000000-0000-4000-8000-000000000011"
    private let savings = "00000000-0000-4000-8000-000000000012"
    private let archived = "00000000-0000-4000-8000-000000000013"

    func testAccountsShowExactRecordedBalancesAndDetailsPreservePagination() throws {
        let fixture = try AuthFixture(accountMode: .browsing)
        let app = try openAccounts(fixture)
        let first = row(everyday, in: app)
        guard first.waitForExistence(timeout: 8) else { return XCTFail("Missing first account page") }
        XCTAssertTrue(first.label.contains("-12.34"))
        XCTAssertTrue(first.label.contains("SEK"))
        capture(app, named: "Accounts overview — PDaOP")

        first.tap()
        let balance = app.staticTexts["accounts.detailBalance"]
        XCTAssertTrue(balance.waitForExistence(timeout: 5))
        XCTAssertEqual(balance.label, "SEK -12.34")
        let metadata = app.staticTexts["accounts.detailMetadata"]
        XCTAssertEqual(metadata.label, "Normal account · SEK · Active")
        capture(app, named: "Account detail — InPc2")
        XCTAssertEqual(fixture.browseRequests.count, 1, "Details must not issue another read")
        app.navigationBars.buttons.firstMatch.tap()

        XCTAssertTrue(first.waitForExistence(timeout: 5))
        app.buttons["accounts.loadMore"].tap()
        let last = row(archived, in: app)
        guard last.waitForExistence(timeout: 5) else { return XCTFail("Missing next account page") }
        XCTAssertEqual(app.buttons.matching(identifier: "accounts.row.\(savings)").count, 1)
        XCTAssertTrue(last.label.contains("Archived"))
        XCTAssertTrue(last.label.contains("92233720368547758.07"))
        XCTAssertFalse(app.buttons["accounts.loadMore"].exists)
        XCTAssertEqual(fixture.browseRequests.count, 2)
        XCTAssertTrue(fixture.browseRequests[1].contains("cursor="))

        last.tap()
        let archivedBalance = app.staticTexts["accounts.detailBalance"]
        XCTAssertTrue(archivedBalance.waitForExistence(timeout: 5))
        XCTAssertTrue(archivedBalance.label.contains("92233720368547758.07"))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(last.waitForExistence(timeout: 5), "Back must preserve the appended page")
        XCTAssertFalse(app.buttons["accounts.loadMore"].exists)
        XCTAssertEqual(fixture.browseRequests.count, 2, "Back must not reload the list")
    }

    func testSavingsOverviewIsASeparateViewOfPostedSavingsAccounts() throws {
        let fixture = try AuthFixture(accountMode: .browsing)
        let app = try openAccounts(fixture)
        XCTAssertTrue(row(savings, in: app).waitForExistence(timeout: 8))

        let overview = app.buttons["savings.overview"]
        guard overview.waitForExistence(timeout: 5) else { return XCTFail("Missing Savings overview") }
        overview.tap()

        let savingsRow = app.buttons["savings.row.\(savings)"]
        XCTAssertTrue(savingsRow.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["savings.row.\(everyday)"].exists)
        savingsRow.tap()
        XCTAssertTrue(app.staticTexts["savings.postedBalance"].waitForExistence(timeout: 8))
    }

    func testUnavailableReadIsNotEmptyAndCanBeRetried() throws {
        let fixture = try AuthFixture(accountMode: .browsingRecovery)
        let app = try openAccounts(fixture)
        guard app.staticTexts["accounts.failure"].waitForExistence(timeout: 8) else {
            return XCTFail("Missing account read failure")
        }
        XCTAssertFalse(app.staticTexts["accounts.empty"].exists)
        XCTAssertFalse(row(everyday, in: app).exists)
        app.buttons["accounts.retry"].tap()
        XCTAssertTrue(row(everyday, in: app).waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["accounts.failure"].exists)
        XCTAssertEqual(fixture.browseRequests.count, 2)
        app.buttons["accounts.refresh"].tap()
        XCTAssertTrue(row(everyday, in: app).waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.browseRequests.count, 3)
    }

    func testExpiredSessionClearsAccountsInsteadOfAppendingAStalePage() throws {
        let fixture = try AuthFixture(accountMode: .browsing)
        let app = try openAccounts(fixture)
        guard row(everyday, in: app).waitForExistence(timeout: 8) else {
            return XCTFail("Missing account list before expiry")
        }
        fixture.revokeAccountAccess()
        app.buttons["accounts.loadMore"].tap()
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 8))
        XCTAssertFalse(row(everyday, in: app).exists)
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertEqual(fixture.browseRequests.count, 1, "Denied profile must stop the page request")
    }

    private func openAccounts(_ fixture: AuthFixture) throws -> XCUIApplication {
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 6))
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        let tab = app.tabBars.firstMatch.buttons["Accounts"]
        XCTAssertTrue(tab.waitForExistence(timeout: 8))
        tab.tap()
        return app
    }

    private func capture(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func row(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons["accounts.row.\(id)"]
    }
}

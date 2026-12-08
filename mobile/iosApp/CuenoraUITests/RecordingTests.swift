import XCTest

final class RecordingTests: XCTestCase {
    func testAccountlessExpenseRequiresReviewAndCancellationDoesNotPost() throws {
        let fixture = try AuthFixture(accountMode: .empty)
        let app = signIn(fixture)
        let deferSetup = app.buttons["onboarding.defer"]
        guard deferSetup.waitForExistence(timeout: 8) else { return XCTFail("Missing optional first-account setup") }
        deferSetup.tap()
        let entry = app.buttons["recording.expense"]
        guard entry.waitForExistence(timeout: 8) else { return XCTFail("Missing expense entry") }
        entry.tap()
        guard enterAmount(app) else { return XCTFail("Missing expense amount") }
        app.buttons["recording.review"].tap()
        let confirm = app.buttons["recording.save"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.transactionWrites.count, 0)
        app.buttons["recording.cancel"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.transactionWrites.count, 0)

        entry.tap()
        guard enterAmount(app) else { return XCTFail("Missing reopened expense form") }
        app.buttons["recording.review"].tap()
        confirm.tap()
        XCTAssertTrue(app.buttons["recording.done"].waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.transactionWrites.count, 1)
        let body = try XCTUnwrap(fixture.transactionWrites.first?.body)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(fields["kind"] as? String, "expense")
        XCTAssertEqual(fields["amount"] as? String, "12.34")
        XCTAssertEqual(fields["currency"] as? String, "SEK")
        XCTAssertTrue(fields["account_id"] is NSNull)
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Europe/Stockholm")
        formatter.dateFormat = "yyyy-MM-dd"
        XCTAssertEqual(fields["occurred_on"] as? String, formatter.string(from: Date()))
    }

    func testLinkedIncomeRecoversOriginalWriteAfterRelaunch() throws {
        let fixture = try AuthFixture(accountMode: .browsing, uncertainTransaction: true)
        let app = signIn(fixture)
        let accounts = app.tabBars.firstMatch.buttons["Accounts"]
        guard accounts.waitForExistence(timeout: 8) else { return XCTFail("Missing Accounts tab") }
        accounts.tap()
        let row = app.buttons["accounts.row.00000000-0000-4000-8000-000000000011"]
        guard row.waitForExistence(timeout: 8) else { return XCTFail("Missing owned account") }
        row.tap()
        let income = app.buttons["recording.income"]
        guard income.waitForExistence(timeout: 8) else { return XCTFail("Missing account income entry") }
        income.tap()
        guard enterAmount(app) else { return XCTFail("Missing income amount") }
        app.buttons["recording.review"].tap()
        XCTAssertEqual(fixture.transactionWrites.count, 0)
        app.buttons["recording.save"].tap()
        guard app.buttons["recording.retryWrite"].waitForExistence(timeout: 8) else {
            return XCTFail("Missing uncertain transaction")
        }
        let first = try XCTUnwrap(fixture.transactionWrites.first)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: first.body) as? [String: Any])
        XCTAssertEqual(fields["kind"] as? String, "income")
        XCTAssertEqual(fields["account_id"] as? String, "00000000-0000-4000-8000-000000000011")
        XCTAssertFalse(first.key.isEmpty)
        app.terminate()

        let reopened = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        let expense = reopened.buttons["recording.expense"]
        guard expense.waitForExistence(timeout: 8) else { return XCTFail("Missing recording entry on restore") }
        expense.tap()
        let retry = reopened.buttons["recording.retryWrite"]
        guard retry.waitForExistence(timeout: 8) else { return XCTFail("Missing original transaction after relaunch") }
        XCTAssertEqual(fixture.transactionWrites.count, 1)
        XCTAssertTrue(reopened.descendants(matching: .any)["recording.summaryKind"].label.contains("Income"))
        retry.tap()
        XCTAssertTrue(reopened.buttons["recording.done"].waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.transactionWrites.count, 2)
        XCTAssertEqual(first.key, fixture.transactionWrites.last?.key)
        XCTAssertEqual(first.body, fixture.transactionWrites.last?.body)
    }

    private func signIn(_ fixture: AuthFixture) -> XCUIApplication {
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        if app.textFields["auth.email"].waitForExistence(timeout: 8) {
            AuthFixture.submit(app, password: "A-synthetic-password-0123")
        }
        return app
    }

    private func enterAmount(_ app: XCUIApplication) -> Bool {
        let amount = app.textFields["recording.amount"]
        guard amount.waitForExistence(timeout: 8) else { return false }
        amount.tap()
        amount.typeText("12.34")
        app.buttons["recording.dismissKeyboard"].tap()
        return true
    }
}

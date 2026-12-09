import XCTest

final class SavingsTests: XCTestCase {
    private let savings = "00000000-0000-4000-8000-000000000012"
    private let everyday = "00000000-0000-4000-8000-000000000011"

    func testEffectiveDatedTermsAndRatesAreSeparateReviewedWrites() throws {
        let fixture = try AuthFixture(accountMode: .browsing, savingsEnabled: true)
        let app = openSavings(fixture)
        let terms = app.buttons["savings.addTerms"]
        reveal(terms, in: app)
        terms.tap()
        enter("2025-01-01", field: "savings.effectiveOn", in: app)
        choose("Monthly", from: "savings.frequency", in: app)
        choose("Do not reinvest", from: "savings.capitalization", in: app)
        reveal(app.buttons["savings.review"], in: app)
        app.buttons["savings.review"].tap()
        XCTAssertTrue(app.buttons["savings.confirm"].waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.savingsWrites.isEmpty)
        app.buttons["savings.confirm"].tap()
        finishWrite(app)
        let termsWrite = try XCTUnwrap(fixture.savingsWrites.first)
        let fields = try object(termsWrite.body)
        XCTAssertTrue(termsWrite.path.hasSuffix("/savings-terms"))
        XCTAssertTrue(termsWrite.key.isEmpty)
        XCTAssertEqual(fields["effective_on"] as? String, "2025-01-01")
        XCTAssertEqual(fields["payout_frequency"] as? String, "monthly")
        XCTAssertEqual(fields["capitalize"] as? Bool, false)

        let rate = app.buttons["savings.addRate"]
        reveal(rate, in: app)
        rate.tap()
        enter("2025-02-01", field: "savings.effectiveOn", in: app)
        enter("3.250001", field: "savings.rate", in: app)
        reveal(app.buttons["savings.review"], in: app)
        app.buttons["savings.review"].tap()
        XCTAssertTrue(app.buttons["savings.confirm"].waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.savingsWrites.count, 1)
        app.buttons["savings.confirm"].tap()
        finishWrite(app)
        let rateWrite = try XCTUnwrap(fixture.savingsWrites.last)
        XCTAssertEqual(fixture.savingsWrites.count, 2)
        XCTAssertTrue(rateWrite.path.hasSuffix("/savings-rates"))
        XCTAssertTrue(rateWrite.key.isEmpty)
        XCTAssertEqual(try object(rateWrite.body)["nominal_annual_percent"] as? String, "3.250001")
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
    }

    func testForecastUsesExplicitDatesAndDoesNotPostOrChangeRecordedBalance() throws {
        let fixture = try AuthFixture(accountMode: .browsing, savingsEnabled: true)
        let app = openSavings(fixture, fromHome: true)
        let calculate = app.buttons["savings.calculate"]
        reveal(calculate, in: app)
        XCTAssertFalse(calculate.isEnabled)
        XCTAssertTrue(fixture.savingsRequests.allSatisfy { !$0.contains("savings-forecast") })
        let zone = try XCTUnwrap(TimeZone(identifier: "Europe/Stockholm"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: Date()))
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = zone
        format.dateFormat = "yyyy-MM-dd"
        let date = format.string(from: tomorrow)
        enter(date, field: "savings.forecastStart", in: app)
        enter(date, field: "savings.forecastEnd", in: app)
        reveal(calculate, in: app)
        calculate.tap()
        let payout = app.staticTexts["savings.projectedPayout"]
        reveal(payout, in: app, fromTop: true)
        XCTAssertTrue(payout.label.contains("922337203685477580.07"))
        XCTAssertTrue(fixture.savingsRequests.contains { $0.contains("start_on=\(date)&end_on=\(date)") })
        XCTAssertTrue(fixture.savingsWrites.isEmpty)
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
        let balance = app.staticTexts["savings.postedBalance"]
        reveal(balance, in: app, fromTop: true)
        XCTAssertTrue(balance.label.contains("101.07"))
    }

    func testActualReceiptIntoAnotherAccountRecoversExactWriteAfterRelaunch() throws {
        let fixture = try AuthFixture(accountMode: .browsing, uncertainTransaction: true, savingsEnabled: true)
        let app = openSavings(fixture)
        let record = app.buttons["savings.recordReceipt"]
        reveal(record, in: app)
        record.tap()
        choose("Everyday · SEK", from: "savings.receiver", in: app)
        enter("4.25", field: "savings.amount", in: app)
        enter("2025-02-27", field: "savings.receivedOn", in: app)
        reveal(app.buttons["savings.review"], in: app)
        app.buttons["savings.review"].tap()
        XCTAssertTrue(app.buttons["savings.confirm"].waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
        app.buttons["savings.confirm"].tap()
        XCTAssertTrue(app.buttons["savings.retryOriginal"].waitForExistence(timeout: 8))
        let original = try XCTUnwrap(fixture.transactionWrites.first)
        let fields = try object(original.body)
        XCTAssertFalse(original.key.isEmpty)
        XCTAssertEqual(fields["kind"] as? String, "interest_income")
        XCTAssertEqual(fields["account_id"] as? String, everyday)
        XCTAssertEqual(fields["amount"] as? String, "4.25")
        XCTAssertEqual(fields["occurred_on"] as? String, "2025-02-27")
        app.terminate()

        let reopened = openSavings(fixture, alreadySignedIn: true)
        let retry = reopened.buttons["savings.retryOriginal"]
        XCTAssertTrue(retry.waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.transactionWrites.count, 1, "Opening recovery must not send a write")
        retry.tap()
        finishWrite(reopened)
        XCTAssertEqual(fixture.transactionWrites.count, 2)
        XCTAssertEqual(fixture.transactionWrites.last?.key, original.key)
        XCTAssertEqual(fixture.transactionWrites.last?.body, original.body)
        XCTAssertTrue(reopened.staticTexts["savings.postedBalance"].label.contains("101.07"))
        reopened.navigationBars.buttons.firstMatch.tap()
        reopened.navigationBars.buttons.firstMatch.tap()
        let receiver = reopened.buttons["accounts.row.\(everyday)"]
        XCTAssertTrue(receiver.waitForExistence(timeout: 5))
        XCTAssertTrue(receiver.label.contains("-8.09"))
    }

    private func openSavings(_ fixture: AuthFixture, alreadySignedIn: Bool = false, fromHome: Bool = false) -> XCUIApplication {
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        if !alreadySignedIn {
            XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 8))
            AuthFixture.submit(app, password: "A-synthetic-password-0123")
        }
        let accounts = app.tabBars.firstMatch.buttons["Accounts"]
        XCTAssertTrue(accounts.waitForExistence(timeout: 8))
        if fromHome {
            app.buttons["savings.fromHome"].tap()
        } else {
            accounts.tap()
            app.buttons["savings.overview"].tap()
        }
        let row = app.buttons["savings.row.\(savings)"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        row.tap()
        XCTAssertTrue(app.staticTexts["savings.postedBalance"].waitForExistence(timeout: 8))
        return app
    }

    private func finishWrite(_ app: XCUIApplication) {
        let refresh = app.buttons["savings.reload"]
        XCTAssertTrue(refresh.waitForExistence(timeout: 8))
        let acknowledgement = app.staticTexts["savings.notice"]
        XCTAssertTrue(acknowledgement.label.contains("confirmed"))
        refresh.tap()
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication, fromTop: Bool = false) {
        if fromTop { for _ in 0..<4 { app.swipeDown() } }
        for _ in 0..<8 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.isHittable, "Could not reveal \(element)")
    }

    private func choose(_ label: String, from id: String, in app: XCUIApplication) {
        let picker = app.buttons[id].firstMatch
        reveal(picker, in: app)
        picker.tap()
        let choice = app.buttons[label].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
    }

    private func enter(_ value: String, field id: String, in app: XCUIApplication) {
        let field = app.textFields[id]
        reveal(field, in: app)
        field.tap()
        field.typeText(value)
        let done = app.buttons["savings.keyboardDone"]
        if done.exists { done.tap() }
    }

    private func object(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}

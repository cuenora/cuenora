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

    func testCrossCurrencyTransferReviewsQuoteAndConfirmsActualAmounts() throws {
        let fixture = try AuthFixture(accountMode: .transfers, uncertainTransaction: true)
        let app = signIn(fixture)
        let entry = app.buttons["recording.transfer"]
        guard entry.waitForExistence(timeout: 8) else { return XCTFail("Missing transfer entry") }
        entry.tap()

        let source = app.buttons["recording.transfer.source"]
        guard source.waitForExistence(timeout: 8) else { return XCTFail("Missing transfer source") }
        source.tap()
        app.buttons["Everyday (SEK)"].tap()
        app.buttons["recording.transfer.destination"].tap()
        app.buttons["Euro account (EUR)"].tap()
        app.textFields["recording.transfer.sentAmount"].tap()
        app.textFields["recording.transfer.sentAmount"].typeText("200")
        app.textFields["recording.transfer.receivedAmount"].tap()
        app.textFields["recording.transfer.receivedAmount"].typeText("17.95")
        app.textFields["recording.transfer.quotedRate"].tap()
        app.textFields["recording.transfer.quotedRate"].typeText("000.0900")
        app.buttons["recording.dismissKeyboard"].tap()
        app.buttons["recording.transfer.review"].tap()

        let warning = app.staticTexts["recording.transfer.rateWarning"]
        XCTAssertTrue(warning.waitForExistence(timeout: 8))
        XCTAssertTrue(warning.label.contains("18.00 EUR"))
        XCTAssertTrue(warning.label.contains("17.95 EUR"))
        XCTAssertTrue(app.descendants(matching: .any)["recording.transfer.recordedRate"].label.contains("0.09 EUR per SEK"))
        XCTAssertEqual(fixture.transactionWrites.count, 0)
        let confirm = app.buttons["recording.save"]
        reveal(confirm, in: app)
        confirm.tap()
        let retryWrite = app.buttons["recording.retryWrite"]
        reveal(retryWrite, in: app)
        guard retryWrite.waitForExistence(timeout: 8) else {
            return XCTFail("Missing uncertain transfer after \(fixture.transactionWrites.count) writes")
        }
        let first = try XCTUnwrap(fixture.transactionWrites.first)
        XCTAssertFalse(first.key.isEmpty)
        app.terminate()
        let reopened = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        let expense = reopened.buttons["recording.expense"]
        guard expense.waitForExistence(timeout: 8) else { return XCTFail("Missing recording entry on restore") }
        expense.tap()
        let retry = reopened.buttons["recording.retryWrite"]
        let restoredWarning = reopened.staticTexts["recording.transfer.rateWarning"]
        reveal(restoredWarning, in: reopened)
        XCTAssertTrue(restoredWarning.waitForExistence(timeout: 8))
        reveal(retry, in: reopened)
        guard retry.waitForExistence(timeout: 8) else { return XCTFail("Missing original transfer after relaunch") }
        XCTAssertEqual(fixture.transactionWrites.count, 1)
        retry.tap()
        XCTAssertTrue(reopened.buttons["recording.done"].waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.transactionWrites.count, 2)
        XCTAssertEqual(fixture.transactionWrites.last?.key, first.key)
        XCTAssertEqual(fixture.transactionWrites.last?.body, first.body)

        let body = try XCTUnwrap(fixture.transactionWrites.first?.body)
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(fields["kind"] as? String, "transfer")
        XCTAssertEqual(fields["account_id"] as? String, "00000000-0000-4000-8000-000000000011")
        XCTAssertEqual(fields["destination_account_id"] as? String, "00000000-0000-4000-8000-000000000014")
        XCTAssertEqual(fields["amount"] as? String, "200.00")
        XCTAssertEqual(fields["currency"] as? String, "SEK")
        XCTAssertEqual(fields["received_amount"] as? String, "17.95")
        XCTAssertEqual(fields["received_currency"] as? String, "EUR")
        XCTAssertEqual(fields["quoted_rate"] as? String, "000.0900")
    }

    func testSameCurrencyTransferRejectsUnequalAmountsAndCancelsReviewedDraft() throws {
        let fixture = try AuthFixture(accountMode: .transfers)
        let app = signIn(fixture)
        let entry = app.buttons["recording.transfer"]
        guard entry.waitForExistence(timeout: 8) else { return XCTFail("Missing transfer entry") }
        entry.tap()
        let source = app.buttons["recording.transfer.source"]
        guard source.waitForExistence(timeout: 8) else { return XCTFail("Missing transfer source") }
        source.tap()
        app.buttons["Everyday (SEK)"].tap()
        app.buttons["recording.transfer.destination"].tap()
        XCTAssertFalse(app.buttons["Everyday (SEK)"].exists)
        app.buttons["SEK savings (SEK)"].tap()
        let sent = app.textFields["recording.transfer.sentAmount"]
        sent.tap()
        sent.typeText("12")
        let received = app.textFields["recording.transfer.receivedAmount"]
        received.tap()
        received.typeText("1")
        app.buttons["recording.dismissKeyboard"].tap()
        let review = app.buttons["recording.transfer.review"]
        reveal(review, in: app)
        review.tap()
        let issue = app.staticTexts["recording.validation.receivedAmount"]
        reveal(issue, in: app)
        XCTAssertTrue(issue.exists)
        XCTAssertEqual(fixture.transactionWrites.count, 0)
        reveal(received, in: app, towardTop: true)
        received.tap()
        received.typeText("2")
        app.buttons["recording.dismissKeyboard"].tap()
        reveal(review, in: app)
        review.tap()
        let confirm = app.buttons["recording.save"]
        reveal(confirm, in: app)
        XCTAssertTrue(confirm.waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["recording.transfer.rateWarning"].exists)
        app.buttons["recording.cancel"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.transactionWrites.count, 0)
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication, towardTop: Bool = false) {
        for _ in 0..<4 {
            if element.isHittable { return }
            let form = app.collectionViews.firstMatch
            if towardTop { form.swipeDown() } else { form.swipeUp() }
        }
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

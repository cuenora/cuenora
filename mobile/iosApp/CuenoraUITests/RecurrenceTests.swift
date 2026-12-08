import XCTest

final class RecurrenceTests: XCTestCase {
    func testUpcomingPaymentsAndRulesDoNotPost() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true)
        let app = fixture.launch()
        guard app.textFields["auth.email"].waitForExistence(timeout: 8) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        let upcoming = app.buttons["recurrence.open"]
        guard upcoming.waitForExistence(timeout: 8) else {
            return XCTFail("Missing Upcoming payments on Home")
        }
        upcoming.tap()
        let payment = app.buttons["recurrence.occurrence.00000000-0000-4000-8000-000000000042"]
        guard payment.waitForExistence(timeout: 8) else {
            return XCTFail("Missing planned payment; fixture reads: \(fixture.recurrenceRequests)")
        }
        payment.tap()
        XCTAssertTrue(app.staticTexts["recurrence.plannedNotice"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Unassigned")).firstMatch.exists)
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["recurrence.rules"].tap()
        XCTAssertTrue(app.buttons["recurrence.rule.00000000-0000-4000-8000-000000000041"].waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.recurrenceRequests.contains("GET /v1/recurring-occurrences?limit=50&state=planned"))
        XCTAssertFalse(fixture.recurrenceRequests.contains { !$0.hasPrefix("GET ") })
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
    }
    func testPauseAndResumeRequireReviewAndKeepThePlannedOccurrence() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true)
        let app = openUpcoming(fixture)
        app.buttons["recurrence.rules"].tap()
        let rule = app.buttons["recurrence.rule.00000000-0000-4000-8000-000000000041"]
        XCTAssertTrue(rule.waitForExistence(timeout: 8))
        rule.tap()
        let pause = app.buttons["recurrence.pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        pause.tap()
        let apply = app.buttons["recurrence.submit"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.recurrenceWrites.isEmpty)
        apply.tap()
        finishWrite(app)
        XCTAssertEqual(fixture.recurrenceWrites.map(\.path), ["/v1/recurring-rules/00000000-0000-4000-8000-000000000041/pause"])
        let resume = app.buttons["recurrence.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        resume.tap()
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
        apply.tap()
        finishWrite(app)
        XCTAssertTrue(pause.waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.recurrenceWrites.count, 2)
        XCTAssertTrue(fixture.recurrenceWrites.last?.path.hasSuffix("/resume") == true)
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(paymentRow(app).waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
    }

    func testAccountlessActualPaymentRetriesOnlyTheOriginalWriteAfterRelaunch() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true, uncertainRecurrence: true)
        let app = openUpcoming(fixture)
        let payment = paymentRow(app)
        XCTAssertTrue(payment.waitForExistence(timeout: 5))
        payment.tap()
        let actual = app.buttons["recurrence.confirm"]
        XCTAssertTrue(actual.waitForExistence(timeout: 5))
        actual.tap()
        let date = app.textFields["recurrence.date"]
        XCTAssertTrue(date.waitForExistence(timeout: 5))
        date.tap()
        date.typeText("2025-02-27")
        let keyboardDone = app.buttons["recurrence.dismissKeyboard"]
        if keyboardDone.exists { keyboardDone.tap() }
        let review = app.buttons["recurrence.review"]
        reveal(review, in: app)
        review.tap()
        let submit = app.buttons["recurrence.submit"]
        reveal(submit, in: app)
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.recurrenceWrites.isEmpty)
        submit.tap()
        let firstRetry = app.buttons["recurrence.retryWrite"]
        reveal(firstRetry, in: app)
        XCTAssertTrue(firstRetry.waitForExistence(timeout: 8))
        let first = try XCTUnwrap(fixture.recurrenceWrites.first)
        XCTAssertFalse(first.key.isEmpty)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: first.body) as? [String: Any])
        XCTAssertEqual(body["amount"] as? String, "19.40")
        XCTAssertEqual(body["occurred_on"] as? String, "2025-02-27")
        XCTAssertTrue(body["account_id"] is NSNull)
        app.terminate()

        let reopened = openUpcoming(fixture, alreadySignedIn: true)
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
        let recovery = reopened.buttons["recurrence.recover"]
        XCTAssertTrue(recovery.waitForExistence(timeout: 5))
        recovery.tap()
        let retry = reopened.buttons["recurrence.retryWrite"]
        reveal(retry, in: reopened)
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
        retry.tap()
        finishWrite(reopened)
        XCTAssertEqual(fixture.recurrenceWrites.count, 2)
        XCTAssertEqual(fixture.recurrenceWrites.last?.body, first.body)
        XCTAssertEqual(fixture.recurrenceWrites.last?.key, first.key)
        XCTAssertEqual(fixture.recurrenceWrites.last?.path, first.path)
        XCTAssertFalse(paymentRow(reopened).exists)
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
    }

    func testCreateAndEditRuleSendOnlyReviewedTerms() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true)
        let app = openUpcoming(fixture)
        app.buttons["recurrence.rules"].tap()
        let create = app.buttons["recurrence.create"]
        guard create.waitForExistence(timeout: 5) else { return XCTFail("Missing create rule") }
        create.tap()
        let amount = app.textFields["recurrence.amount"]
        guard amount.waitForExistence(timeout: 5) else { return XCTFail("Missing rule amount") }
        amount.tap()
        amount.typeText("22.15")
        dismissKeyboard(app)
        enterDate("2025-03-01", in: app)
        let zone = app.buttons["recurrence.zone"]
        reveal(zone, in: app)
        zone.tap()
        let search = app.searchFields.firstMatch
        guard search.waitForExistence(timeout: 5) else { return XCTFail("Missing time-zone search") }
        search.tap()
        search.typeText("Europe/Stockholm")
        app.buttons["Europe/Stockholm"].tap()
        let review = app.buttons["recurrence.review"]
        reveal(review, in: app)
        review.tap()
        let submit = app.buttons["recurrence.submit"]
        reveal(submit, in: app)
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.recurrenceWrites.isEmpty)
        submit.tap()
        finishWrite(app)
        let created = try XCTUnwrap(fixture.recurrenceWrites.first)
        let terms = try XCTUnwrap(JSONSerialization.jsonObject(with: created.body) as? [String: Any])
        XCTAssertEqual(terms["amount"] as? String, "22.15")
        XCTAssertEqual(terms["starts_on"] as? String, "2025-03-01")
        XCTAssertEqual(terms["time_zone"] as? String, "Europe/Stockholm")
        XCTAssertTrue(terms["account_id"] is NSNull)
        XCTAssertFalse(created.key.isEmpty)

        let row = app.buttons["recurrence.rule.00000000-0000-4000-8000-000000000044"]
        guard row.waitForExistence(timeout: 5) else { return XCTFail("Missing new rule") }
        row.tap()
        app.buttons["recurrence.edit"].tap()
        let memo = app.textFields["Description (optional)"]
        guard memo.waitForExistence(timeout: 5) else { return XCTFail("Missing edit form") }
        memo.tap()
        memo.typeText("Updated plan")
        dismissKeyboard(app)
        reveal(review, in: app)
        review.tap()
        reveal(submit, in: app)
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
        submit.tap()
        finishWrite(app)
        XCTAssertEqual(fixture.recurrenceWrites.count, 2)
        let update = try XCTUnwrap(fixture.recurrenceWrites.last)
        let patch = try XCTUnwrap(JSONSerialization.jsonObject(with: update.body) as? [String: String])
        XCTAssertEqual(patch, ["description": "Updated plan"])
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
    }

    func testPostponeAndSkipNeverRecordAnExpense() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true)
        let app = openUpcoming(fixture)
        let payment = paymentRow(app)
        guard payment.waitForExistence(timeout: 5) else { return XCTFail("Missing planned payment") }
        payment.tap()
        app.buttons["recurrence.postpone"].tap()
        enterDate("2025-03-02", in: app)
        let review = app.buttons["recurrence.review"]
        reveal(review, in: app)
        review.tap()
        let submit = app.buttons["recurrence.submit"]
        reveal(submit, in: app)
        XCTAssertTrue(fixture.recurrenceWrites.isEmpty)
        submit.tap()
        finishWrite(app)
        let postponed = try XCTUnwrap(fixture.recurrenceWrites.first)
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: postponed.body) as? [String: String])
        XCTAssertEqual(body, ["due_on": "2025-03-02"])
        XCTAssertFalse(postponed.key.isEmpty)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "2025-03-02")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "2025-02-28")).firstMatch.exists)
        app.buttons["recurrence.skip"].tap()
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
        submit.tap()
        finishWrite(app)
        XCTAssertTrue(fixture.recurrenceWrites.last?.path.hasSuffix("/skip") == true)
        XCTAssertEqual(fixture.recurrenceWrites.count, 2)
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertFalse(payment.exists)
    }

    func testRetryLoadsSameOccurrencePageWithoutDiscardingPreviousRows() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true, pagedRecurrence: true)
        let app = openUpcoming(fixture)
        let first = paymentRow(app)
        guard first.waitForExistence(timeout: 5) else { return XCTFail("Missing first page") }
        app.buttons["Load more payments"].tap()
        let retry = app.buttons["Try again"]
        guard retry.waitForExistence(timeout: 5) else { return XCTFail("Missing page retry") }
        XCTAssertTrue(first.exists)
        retry.tap()
        let second = app.buttons["recurrence.occurrence.00000000-0000-4000-8000-000000000045"]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        XCTAssertTrue(first.exists)
        XCTAssertFalse(app.buttons["Load more payments"].exists)
        XCTAssertEqual(
            fixture.recurrenceRequests.filter { $0.contains("/v1/recurring-occurrences") },
            [
                "GET /v1/recurring-occurrences?limit=50&state=planned",
                "GET /v1/recurring-occurrences?limit=50&cursor=next&state=planned",
                "GET /v1/recurring-occurrences?limit=50&cursor=next&state=planned",
            ]
        )
        XCTAssertTrue(fixture.recurrenceWrites.isEmpty)
    }

    func testDismissingDeniedReviewDoesNotRestoreStalePayments() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true)
        let app = openUpcoming(fixture)
        startActualPayment(app)
        fixture.denyRecurrenceAccess()
        let review = app.buttons["recurrence.review"]
        reveal(review, in: app)
        review.tap()
        let denied = app.staticTexts["Upcoming payments unavailable"]
        XCTAssertTrue(denied.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["recurrence.close"].exists)
        XCTAssertFalse(app.buttons["recurrence.confirm"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(denied.exists)
        XCTAssertFalse(paymentRow(app).exists)
        XCTAssertTrue(fixture.recurrenceWrites.isEmpty)
    }

    func testFailedReloadAfterConfirmationStaysVisibleAfterClosingReview() throws {
        let fixture = try AuthFixture(recurrenceEnabled: true)
        let app = openUpcoming(fixture)
        startActualPayment(app)
        let review = app.buttons["recurrence.review"]
        reveal(review, in: app)
        review.tap()
        let submit = app.buttons["recurrence.submit"]
        reveal(submit, in: app)
        fixture.failFirstReadAfterConfirmation()
        submit.tap()
        finishWrite(app)

        let retry = app.buttons["Try again"]
        XCTAssertTrue(retry.waitForExistence(timeout: 8))
        let confirm = app.buttons["recurrence.confirm"]
        // An unavailable action may be disabled or omitted by the native accessibility tree.
        XCTAssertFalse(confirm.exists && confirm.isEnabled)
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
        retry.tap()
        XCTAssertTrue(app.staticTexts["This payment is no longer in the list."].waitForExistence(timeout: 5))
        XCTAssertFalse(confirm.exists)
        XCTAssertEqual(fixture.recurrenceWrites.count, 1)
    }

    private func startActualPayment(_ app: XCUIApplication) {
        let payment = paymentRow(app)
        XCTAssertTrue(payment.waitForExistence(timeout: 5))
        payment.tap()
        let confirm = app.buttons["recurrence.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        enterDate("2025-02-27", in: app)
    }

    private func enterDate(_ date: String, in app: XCUIApplication) {
        let field = app.textFields["recurrence.date"]
        reveal(field, in: app)
        field.tap()
        field.typeText(date)
        dismissKeyboard(app)
    }

    private func dismissKeyboard(_ app: XCUIApplication) {
        let done = app.buttons["recurrence.dismissKeyboard"]
        if done.exists { done.tap() }
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<4 where !element.isHittable { app.swipeUp() }
    }

    private func openUpcoming(_ fixture: AuthFixture, alreadySignedIn: Bool = false) -> XCUIApplication {
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        if !alreadySignedIn {
            XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 8))
            AuthFixture.submit(app, password: "A-synthetic-password-0123")
        }
        let upcoming = app.buttons["recurrence.open"]
        XCTAssertTrue(upcoming.waitForExistence(timeout: 8))
        upcoming.tap()
        return app
    }

    private func paymentRow(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["recurrence.occurrence.00000000-0000-4000-8000-000000000042"]
    }

    private func finishWrite(_ app: XCUIApplication) {
        let done = app.buttons["recurrence.done"]
        reveal(done, in: app)
        XCTAssertTrue(done.waitForExistence(timeout: 8))
        done.tap()
    }
}

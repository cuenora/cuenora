import Network
import XCTest

final class AppShellTests: XCTestCase {
    func testNativeTabsOpenEachDestination() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch()
        guard app.textFields["auth.email"].waitForExistence(timeout: 5) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(app, password: "A-synthetic-password-0123")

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

    func testAccessibilityTextUsesFullWidthDestinationList() throws {
        let fixture = try AuthFixture()
        let signedIn = fixture.launch()
        guard signedIn.textFields["auth.email"].waitForExistence(timeout: 5) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(signedIn, password: "A-synthetic-password-0123")
        XCTAssertTrue(signedIn.staticTexts["destination.home"].waitForExistence(timeout: 8))
        signedIn.terminate()
        let app = fixture.launch(arguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])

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

final class AuthenticationTests: XCTestCase {
    func testBrandRemainsVisibleAcrossAuthenticationModes() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch()
        let brand = app.images["auth.brand"]
        guard brand.waitForExistence(timeout: 5) else {
            return XCTFail("Missing Cuenora wordmark")
        }
        let title = app.staticTexts["auth.title"]
        XCTAssertEqual(brand.label, "Cuenora")
        XCTAssertEqual(title.label, "Sign in")
        capture(app, named: "Cuenora sign-in")

        app.buttons["auth.switchMode"].tap()
        XCTAssertTrue(brand.exists)
        XCTAssertEqual(title.label, "Create account")
        XCTAssertTrue(app.staticTexts["Use 15–128 characters."].waitForExistence(timeout: 3))
        capture(app, named: "Cuenora registration")

        app.buttons["auth.switchMode"].tap()
        XCTAssertEqual(title.label, "Sign in")
        XCTAssertTrue(fixture.requests.isEmpty)
    }

    private func capture(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testRegistrationIsGenericAndDoesNotSignIn() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch()
        let register = app.buttons["auth.switchMode"]
        guard register.waitForExistence(timeout: 5) else {
            return XCTFail("Missing registration entry point")
        }
        register.tap()
        AuthFixture.submit(app, password: "A-synthetic-password-0123")

        let notice = app.staticTexts["auth.notice"]
        guard notice.waitForExistence(timeout: 5) else {
            return XCTFail("Missing registration response")
        }
        XCTAssertTrue(notice.label.contains("If registration can proceed"))
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertEqual(fixture.requests, ["register"])
    }

    func testRejectedLoginKeepsShellHiddenAndAllowsRetry() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch()
        guard app.textFields["auth.email"].waitForExistence(timeout: 5) else {
            return XCTFail("Missing sign-in form")
        }
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.staticTexts["auth.validation"].waitForExistence(timeout: 5))
        XCTAssertTrue(fixture.requests.isEmpty)
        AuthFixture.submit(app, password: "denied-at-fixture")
        XCTAssertTrue(app.staticTexts["auth.notice"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["auth.notice"].label.contains("Email or password"))
        XCTAssertFalse(app.tabBars.firstMatch.exists)

        AuthFixture.enterPassword(app, "A-synthetic-password-0123")
        app.buttons["auth.submit"].tap()
        XCTAssertTrue(app.staticTexts["destination.home"].waitForExistence(timeout: 8))
        XCTAssertEqual(fixture.requests, ["login", "login"])
    }

    func testSessionRestoresWithRotationAndDoesNotReturnAfterSignOut() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch()
        guard app.textFields["auth.email"].waitForExistence(timeout: 5) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        XCTAssertTrue(app.staticTexts["destination.home"].waitForExistence(timeout: 8))
        app.terminate()

        let restored = fixture.launch()
        XCTAssertTrue(restored.staticTexts["destination.home"].waitForExistence(timeout: 8))
        restored.buttons["auth.signOut"].tap()
        XCTAssertTrue(restored.textFields["auth.email"].waitForExistence(timeout: 8))
        XCTAssertFalse(restored.tabBars.firstMatch.exists)
        let revocation = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            fixture.requests.last == "logout"
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [revocation], timeout: 5), .completed)
        restored.terminate()

        let signedOut = fixture.launch()
        XCTAssertTrue(signedOut.textFields["auth.email"].waitForExistence(timeout: 8))
        XCTAssertFalse(signedOut.tabBars.firstMatch.exists)
        XCTAssertEqual(fixture.requests, ["login", "refresh", "logout"])
    }

    func testRejectedRestorationReturnsToSignInWithoutReplayingOnNextLaunch() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch()
        guard app.textFields["auth.email"].waitForExistence(timeout: 8) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        guard app.staticTexts["destination.home"].waitForExistence(timeout: 8) else {
            return XCTFail("Missing authenticated home")
        }
        app.terminate()

        fixture.rejectRefresh()
        let expired = fixture.launch()
        let notice = expired.staticTexts["auth.notice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 8))
        XCTAssertEqual(notice.label, "Your session expired. Sign in again.")
        XCTAssertTrue(expired.textFields["auth.email"].exists)
        XCTAssertFalse(expired.tabBars.firstMatch.exists)
        XCTAssertEqual(fixture.requests, ["login", "refresh"])
        expired.terminate()

        let signedOut = fixture.launch()
        XCTAssertTrue(signedOut.textFields["auth.email"].waitForExistence(timeout: 8))
        XCTAssertFalse(signedOut.tabBars.firstMatch.exists)
        XCTAssertFalse(signedOut.staticTexts["auth.notice"].exists)
        XCTAssertEqual(fixture.requests, ["login", "refresh"])
    }
}

final class FirstAccountTests: XCTestCase {
    func testVerifiedProfileReviewsExactOpeningBeforeCreatingAccount() throws {
        let fixture = try AuthFixture(accountMode: .needsVerification)
        let app = fixture.launch(arguments: ["-AppleLocale", "sv_SE"])
        guard app.textFields["auth.email"].waitForExistence(timeout: 5) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        let request = app.buttons["onboarding.requestVerification"]
        guard request.waitForExistence(timeout: 8) else {
            return XCTFail("Missing email verification gate")
        }
        request.tap()
        XCTAssertTrue(app.staticTexts["onboarding.notice"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["onboarding.add"].exists)
        XCTAssertTrue(fixture.accountWrites.isEmpty)

        fixture.acceptBrowserVerification()
        app.buttons["onboarding.recheck"].tap()
        let add = app.buttons["onboarding.add"]
        guard add.waitForExistence(timeout: 8) else {
            return XCTFail("Verified first-use state unavailable")
        }
        app.buttons["onboarding.defer"].tap()
        let homeResume = app.buttons["onboarding.resume"]
        guard homeResume.waitForExistence(timeout: 5) else {
            return XCTFail("First-account setup must remain reachable from Home")
        }
        homeResume.tap()
        guard add.waitForExistence(timeout: 5) else {
            return XCTFail("Retrying first-account setup from Home must reopen the form")
        }
        app.buttons["onboarding.defer"].tap()
        let accountsTab = app.tabBars.firstMatch.buttons["Accounts"]
        XCTAssertTrue(accountsTab.waitForExistence(timeout: 5))
        accountsTab.tap()
        XCTAssertTrue(app.staticTexts["accounts.empty"].waitForExistence(timeout: 5))
        let resume = app.buttons["accounts.addFirst"]
        guard resume.waitForExistence(timeout: 5) else {
            return XCTFail("First-account setup is not reachable from the empty account list")
        }
        resume.tap()
        add.tap()
        let name = app.textFields["onboarding.name"]
        name.tap()
        name.typeText("First account")
        app.switches["onboarding.opening"].tap()
        app.buttons["onboarding.chooseZone"].tap()
        let search = app.searchFields.firstMatch
        guard search.waitForExistence(timeout: 5) else {
            return XCTFail("Missing searchable zone picker")
        }
        search.tap()
        search.typeText("Europe/Stockholm")
        app.collectionViews.buttons["Europe/Stockholm"].tap()
        app.buttons["onboarding.confirmZone"].tap()
        let amount = app.textFields["onboarding.amount"]
        guard amount.waitForExistence(timeout: 5) else {
            return XCTFail("Missing opening amount after explicit time zone confirmation")
        }
        XCTAssertEqual(fixture.confirmedZone, "Europe/Stockholm")
        amount.tap()
        amount.typeText("-12.34")
        app.buttons["onboarding.review"].tap()
        let save = app.buttons["onboarding.save"]
        guard save.waitForExistence(timeout: 5) else {
            return XCTFail("Missing explicit review")
        }
        XCTAssertTrue(app.descendants(matching: .any)["onboarding.reviewAmount"].label.contains("-12.34"))
        XCTAssertTrue(fixture.accountWrites.isEmpty, "Review must not post")
        save.tap()
        XCTAssertTrue(app.buttons["onboarding.continue"].waitForExistence(timeout: 8))
        guard let write = fixture.accountWrites.first else { return XCTFail("Missing create request") }
        XCTAssertEqual(fixture.accountWrites.count, 1)
        XCTAssertFalse(write.key.isEmpty)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: write.body) as? [String: Any])
        let opening = try XCTUnwrap(json["opening_balance"] as? [String: String])
        XCTAssertEqual(json["name"] as? String, "First account")
        XCTAssertEqual(json["account_type"] as? String, "normal")
        XCTAssertEqual(json["currency"] as? String, "SEK")
        XCTAssertEqual(opening["amount"], "-12.34")
        XCTAssertNotNil(opening["occurred_on"]?.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression))
        app.buttons["onboarding.continue"].tap()
        XCTAssertTrue(app.staticTexts["destination.home"].waitForExistence(timeout: 5))
        accountsTab.tap()
        let created = app.buttons["accounts.row.00000000-0000-4000-8000-000000000003"]
        XCTAssertTrue(created.waitForExistence(timeout: 8), "Previously empty Accounts must reload after creation")
        XCTAssertTrue(created.label.contains("-12,34"))
        XCTAssertFalse(app.staticTexts["accounts.empty"].exists)
    }

    func testUncertainAccountUsesSameKeyAndBodyAfterRelaunch() throws {
        let fixture = try AuthFixture(accountMode: .ambiguous)
        let app = fixture.launch()
        guard app.textFields["auth.email"].waitForExistence(timeout: 5) else {
            return XCTFail("Missing sign-in form")
        }
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        let add = app.buttons["onboarding.add"]
        guard add.waitForExistence(timeout: 8) else {
            return XCTFail("Missing first-account entry")
        }
        add.tap()
        let name = app.textFields["onboarding.name"]
        name.tap()
        name.typeText("Restart recovery")
        app.buttons["onboarding.review"].tap()
        app.buttons["onboarding.save"].tap()
        let retry = app.buttons["onboarding.retryWrite"]
        let firstResult = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            retry.exists && retry.isEnabled && fixture.accountWrites.count == 1
        }, object: nil)
        guard XCTWaiter.wait(for: [firstResult], timeout: 8) == .completed else {
            return XCTFail("Missing uncertain account state")
        }
        app.terminate()

        let reopened = fixture.launch()
        let retryAfterLaunch = reopened.buttons["onboarding.retryWrite"]
        guard retryAfterLaunch.waitForExistence(timeout: 8) else {
            return XCTFail("Missing journal recovery after relaunch")
        }
        XCTAssertEqual(fixture.accountWrites.count, 1, "Restore must not replay a write")
        XCTAssertFalse(reopened.buttons["onboarding.add"].exists)
        retryAfterLaunch.tap()
        XCTAssertTrue(reopened.buttons["onboarding.continue"].waitForExistence(timeout: 8))
        let writes = fixture.accountWrites
        XCTAssertEqual(writes.count, 2)
        XCTAssertEqual(writes.first?.key, writes.last?.key)
        XCTAssertEqual(writes.first?.body, writes.last?.body)
    }
}

final class TransactionHistoryTests: XCTestCase {
    func testReadsPagesAndAppliesOnlyCommittedFilterDrafts() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        defer { app.terminate() }
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 6))
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        let tab = app.tabBars.firstMatch.buttons["Transactions"]
        XCTAssertTrue(tab.waitForExistence(timeout: 8))
        tab.tap()
        let transfer = app.staticTexts["Fixture transfer"]
        guard transfer.waitForExistence(timeout: 6) else { return XCTFail("Missing recorded transfer") }
        XCTAssertTrue(app.staticTexts["Sent: SEK 200.00"].exists)
        XCTAssertTrue(app.staticTexts["Received: EUR 18.00"].exists)
        XCTAssertEqual(app.staticTexts.matching(identifier: "Fixture transfer").count, 1)
        capture(app, "Transaction history — EBFeU")

        app.buttons["history.loadMore"].tap()
        XCTAssertTrue(app.staticTexts["Fixture expense"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Unassigned"].exists)
        XCTAssertEqual(fixture.historyRequests.count, 2)
        XCTAssertTrue(fixture.historyRequests[1].contains("cursor="))

        app.buttons["history.filters"].tap()
        capture(app, "Transaction filters — XtxVR")
        app.buttons["history.account"].tap()
        app.buttons["Unassigned"].tap()
        app.buttons["history.cancel"].tap()
        XCTAssertEqual(fixture.historyRequests.count, 2)

        app.buttons["history.filters"].tap()
        app.buttons["history.account"].tap()
        app.buttons["Unassigned"].tap()
        app.buttons["history.apply"].tap()
        XCTAssertTrue(app.staticTexts["history.empty"].waitForExistence(timeout: 6))
        XCTAssertTrue(fixture.historyRequests.last?.contains("account_id=none") == true)
        XCTAssertFalse(fixture.historyRequests.last?.contains("cursor=") == true)

        app.buttons["history.clear"].tap()
        XCTAssertTrue(transfer.waitForExistence(timeout: 6))
        XCTAssertEqual(fixture.historyRequests.last, "/v1/transactions?limit=50")
        XCTAssertTrue(fixture.transactionWrites.isEmpty)
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

final class AuthFixture {
    private func dashboardReport(_ path: String) -> (String, String) {
        let url = URLComponents(string: path)
        func query(_ name: String) -> String? { url?.queryItems?.first { $0.name == name }?.value }
        let currencies = ["SEK", "EUR", "USD"]
        if url?.path == "/v1/reports/account-planning" {
            return ("200 OK", Self.json([
                "as_of": "2026-12-09T12:00:00Z", "through": query("through") ?? "2026-12-31", "complete": false,
                "accounts": [
                    ["account_id": "00000000-0000-4000-8000-000000000021", "name": "Everyday",
                     "account_type": "normal", "status": "active", "currency": "SEK", "current_balance": "20.00",
                     "pending_total": "25.00", "projected_total": "3.00", "planning_difference": "-8.00", "complete": true],
                    ["account_id": "00000000-0000-4000-8000-000000000022", "name": "Holiday",
                     "account_type": "savings", "status": "archived", "currency": "EUR", "current_balance": "9.00",
                     "pending_total": "2.00", "projected_total": "0.00", "planning_difference": NSNull(), "complete": false],
                ],
                "unassigned": currencies.map { ["currency": $0, "pending_total": "0.00", "projected_total": "0.00", "complete": true] },
            ]))
        }
        guard let from = query("date_from"), let to = query("date_to") else { return ("400 Bad Request", "{}") }
        let rows: [[String: Any]] = currencies.map { currency in
            let flows = ["income": currency == "SEK" ? "23.00" : "0.00",
                         "expenses": currency == "SEK" ? "4.00" : "0.00",
                         "net_flow": currency == "SEK" ? "19.00" : "0.00"]
            switch url?.path {
            case "/v1/reports/monthly-flows":
                return ["currency": currency, "months": [flows.merging([
                    "month": String(from.prefix(7)), "date_from": from, "date_to": to,
                ]) { first, _ in first }]]
            case "/v1/reports/expense-distribution":
                let categories: [[String: Any]] = (1...8).map { index in
                    let named = index < 8
                    return [
                        "category_id": named ? String(format: "00000000-0000-4000-8000-%012d", index) as Any : NSNull(),
                        "code": named ? "category-\(index)" as Any : NSNull(),
                        "name": named ? "Category \(index)" as Any : NSNull(),
                        "expenses": index == 8 ? flows["expenses"]! : "0.00",
                        "percentage": currency == "SEK" ? (named ? "0.00" : "100.00") as Any : NSNull(),
                    ]
                }
                return ["currency": currency, "expenses": flows["expenses"]!, "categories": categories]
            case "/v1/reports/flows":
                return ["currency": currency, "income": flows["income"]!, "expenses": flows["expenses"]!, "net_flow": flows["net_flow"]!]
            default:
                return [:]
            }
        }
        guard rows.allSatisfy({ !$0.isEmpty }) else { return ("404 Not Found", "{}") }
        return ("200 OK", Self.json(["date_from": from, "date_to": to, "currencies": rows]))
    }

    private let queue = DispatchQueue(label: "org.cuenora.ios.tests.auth-fixture")
    private let listener: NWListener
    private var seen: [String] = []
    private var refreshRejected = false
    private var writes: [(key: String, body: Data)] = []
    private let accountMode: AccountMode
    private var recurrencePaths: [String] = []
    private var recurrenceCommands: [(path: String, key: String, body: Data)] = []
    private let recurrenceEnabled: Bool
    private let uncertainRecurrence: Bool
    private let pagedRecurrence: Bool
    private var occurrencePageAttempts = 0
    private var recurrenceAccessDenied = false
    private var failReadAfterConfirm = false
    private var rulePaused = false
    private var extraRule: [String: Any]?
    private var paymentRecorded = false
    private var paymentDue = "2025-02-28"
    var recurrenceWrites: [(path: String, key: String, body: Data)] { queue.sync { recurrenceCommands } }
    var recurrenceRequests: [String] { queue.sync { recurrencePaths } }
    private var historyPaths: [String] = []
    var historyRequests: [String] { queue.sync { historyPaths } }
    private var recorded: [(key: String, body: Data)] = []
    private let uncertainTransaction: Bool
    private let savingsEnabled: Bool
    private var savingsPaths: [String] = []
    private var savingsConfigurations: [(path: String, body: Data, key: String)] = []
    private var savingsVersions: [String: [[String: Any]]] = [:]
    private var interestRecorded = false
    var savingsRequests: [String] { queue.sync { savingsPaths } }
    var savingsWrites: [(path: String, body: Data, key: String)] { queue.sync { savingsConfigurations } }
    private var verified: Bool
    private var zone: String?
    private var listingPaths: [String] = []
    private var savedAccount: [String: String]?
    private var accountAccessRevoked = false

    enum AccountMode { case existing, empty, needsVerification, ambiguous, browsing, browsingRecovery, transfers }
    var browseRequests: [String] { queue.sync { listingPaths } }
    func revokeAccountAccess() { queue.sync { accountAccessRevoked = true } }
    func denyRecurrenceAccess() { queue.sync { recurrenceAccessDenied = true } }
    func failFirstReadAfterConfirmation() { queue.sync { failReadAfterConfirm = true } }

    var requests: [String] { queue.sync { seen } }
    func rejectRefresh() { queue.sync { refreshRejected = true } }
    var transactionWrites: [(key: String, body: Data)] { queue.sync { recorded } }
    var accountWrites: [(key: String, body: Data)] { queue.sync { writes } }
    var confirmedZone: String? { queue.sync { zone } }
    func acceptBrowserVerification() { queue.sync { verified = true } }

    init(accountMode: AccountMode = .existing, uncertainTransaction: Bool = false,
         savingsEnabled: Bool = false, recurrenceEnabled: Bool = false, uncertainRecurrence: Bool = false, pagedRecurrence: Bool = false) throws {
        self.savingsEnabled = savingsEnabled
        self.recurrenceEnabled = recurrenceEnabled
        self.uncertainRecurrence = uncertainRecurrence
        self.pagedRecurrence = pagedRecurrence
        self.uncertainTransaction = uncertainTransaction
        self.accountMode = accountMode
        verified = accountMode != .needsVerification
        zone = accountMode == .needsVerification ? nil : "Europe/Stockholm"
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        listener = try NWListener(using: parameters)
        let ready = XCTestExpectation(description: "Loopback auth fixture is ready")
        listener.stateUpdateHandler = { state in
            if case .ready = state { ready.fulfill() }
        }
        listener.newConnectionHandler = { [weak self] connection in
            guard let self else { connection.cancel(); return }
            connection.start(queue: self.queue)
            self.receive(connection, buffered: Data())
        }
        listener.start(queue: queue)
        guard XCTWaiter.wait(for: [ready], timeout: 5) == .completed else {
            listener.cancel()
            throw FixtureError.listenerNotReady
        }
    }

    deinit { listener.cancel() }

    func launch(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        let port = listener.port?.rawValue ?? 0
        app.launchArguments = ["--ui-test-auth-port", String(port)] + arguments
        app.launch()
        return app
    }

    static func submit(_ app: XCUIApplication, password: String) {
        let email = app.textFields["auth.email"]
        email.tap()
        email.typeText("auth-test@example.invalid")
        enterPassword(app, password)
        app.buttons["auth.submit"].tap()
    }

    static func enterPassword(_ app: XCUIApplication, _ password: String) {
        let field = app.secureTextFields["auth.password"]
        field.tap()
        field.typeText(password)
        XCTAssertEqual((field.value as? String)?.count, password.count, "Secure input did not retain the expected length")
    }

    private func receive(_ connection: NWConnection, buffered: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, done, error in
            guard let self, error == nil else { connection.cancel(); return }
            let bytes = buffered + (data ?? Data())
            guard bytes.count <= 16_384 else { connection.cancel(); return }
            if let boundary = bytes.range(of: Data("\r\n\r\n".utf8)) {
                let header = String(decoding: bytes[..<boundary.lowerBound], as: UTF8.self)
                let length = header.components(separatedBy: "\r\n")
                    .first { $0.lowercased().hasPrefix("content-length:") }
                    .flatMap { Int($0.dropFirst(15).trimmingCharacters(in: .whitespaces)) } ?? 0
                let payload = bytes[boundary.upperBound...]
                if length >= 0, payload.count >= length {
                    self.respond(connection, header: header, body: Data(payload.prefix(length)))
                    return
                }
            }
            if done { connection.cancel() } else { self.receive(connection, buffered: bytes) }
        }
    }

    private func respond(_ connection: NWConnection, header: String, body: Data) {
        let request = header.split(separator: " ")
        let method = request.first
        let path = request.dropFirst().first
        if let method, let path, path.hasPrefix("/v1/recurring-") { recurrencePaths.append("\(method) \(path)") }
        let headers = header.components(separatedBy: "\r\n")
        func value(_ name: String) -> String? {
            headers.first { $0.lowercased().hasPrefix(name.lowercased() + ":") }
                .map { $0.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces) }
        }
        let payload = (try? JSONSerialization.jsonObject(with: body)) as? [String: String]
        let reply: (String, String)
        switch path {
        case let report? where method == "GET" && report.hasPrefix("/v1/reports/")
            && value("Authorization") == "Bearer fixture-access":
            reply = dashboardReport(String(report))
        case "/v1/me" where recurrenceAccessDenied:
            reply = ("403 Forbidden", "{}")
        case "/v1/me" where accountAccessRevoked:
            reply = ("401 Unauthorized", "{}")
        case "/v1/me" where value("Authorization") == "Bearer fixture-access":
            if method == "PATCH", let confirmed = payload?["time_zone"], confirmed == "Etc/UTC" ||
                TimeZone.knownTimeZoneIdentifiers.contains(confirmed) {
                zone = confirmed
            }
            reply = ("200 OK", Self.json([
                "id": "00000000-0000-4000-8000-000000000001",
                "email_verified": verified,
                "time_zone": zone as Any? ?? NSNull(),
            ]))
        case "/v1/accounts?limit=1" where value("Authorization") == "Bearer fixture-access" && verified:
            let accounts: [[String: String]] = [.existing, .browsing, .browsingRecovery, .transfers].contains(accountMode) ? [[
                "id": "00000000-0000-4000-8000-000000000002",
                "name": "Existing account", "account_type": "normal", "currency": "SEK",
                "status": "active", "balance": "0.00",
            ]] : []
            reply = ("200 OK", Self.json(["accounts": accounts, "next_cursor": NSNull()]))
        case "/v1/accounts?limit=20", "/v1/accounts?limit=20&cursor=00000000-0000-4000-8000-000000000012":
            if value("Authorization") == "Bearer fixture-access" && verified {
                listingPaths.append(String(path ?? ""))
                reply = browseReply(hasCursor: path?.contains("cursor=") == true)
            } else {
                reply = ("403 Forbidden", "{}")
            }
        case "/v1/accounts?limit=100" where value("Authorization") == "Bearer fixture-access" && verified:
            let accounts: [[String: String]] = accountMode == .empty ? [] : [[
                "id": "00000000-0000-4000-8000-000000000011", "name": "Everyday",
                "account_type": "normal", "currency": "SEK", "status": "active", "balance": "-12.34",
            ]] + (accountMode == .transfers ? [[
                "id": "00000000-0000-4000-8000-000000000014", "name": "Euro account",
                "account_type": "normal", "currency": "EUR", "status": "active", "balance": "0.00",
            ], [
                "id": "00000000-0000-4000-8000-000000000015", "name": "SEK savings",
                "account_type": "savings", "currency": "SEK", "status": "active", "balance": "0.00",
            ]] : [])
            reply = ("200 OK", Self.json(["accounts": accounts, "next_cursor": NSNull()]))
        case let route? where route.hasPrefix("/v1/accounts/00000000-0000-4000-8000-000000000012/savings-")
            && savingsEnabled && verified && value("Authorization") == "Bearer fixture-access":
            reply = savingsReply(method: String(method ?? ""), path: String(route), key: value("Idempotency-Key") ?? "", body: body)
        case let route? where route.hasPrefix("/v1/recurring-") && recurrenceEnabled
            && verified && value("Authorization") == "Bearer fixture-access":
            reply = recurrenceReply(method: String(method ?? ""), path: String(route), key: value("Idempotency-Key") ?? "", body: body)
        case "/v1/categories" where recurrenceEnabled && value("Authorization") == "Bearer fixture-access" && verified:
            let names = ["rent", "utilities", "groceries", "transport", "insurance", "subscriptions", "health", "dining", "other", "salary"]
            let categories = names.enumerated().map { index, name in
                ["id": String(format: "00000000-0000-4000-8000-%012x", 64 + index),
                 "kind": name == "salary" ? "income" : "expense", "code": name, "name": name.capitalized]
            }
            reply = ("200 OK", Self.json(["categories": categories]))
        case "/v1/categories" where value("Authorization") == "Bearer fixture-access" && verified:
            reply = ("200 OK", #"{"categories":[]}"#)
        case let historyPath? where method == "GET" && historyPath.hasPrefix("/v1/transactions?")
            && verified && value("Authorization") == "Bearer fixture-access":
            historyPaths.append(String(historyPath))
            reply = historyReply(String(historyPath))
        case "/v1/transactions" where method == "POST" && verified && value("Authorization") == "Bearer fixture-access":
            let key = value("Idempotency-Key") ?? ""
            let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
            recorded.append((key: key, body: body))
            if let fields, !key.isEmpty {
                if uncertainTransaction && recorded.count == 1 {
                    reply = ("503 Unavailable", "{}")
                } else if uncertainTransaction && (key != recorded[0].key || body != recorded[0].body) {
                    reply = ("409 Conflict", "{}")
                } else {
                    if savingsEnabled && fields["kind"] as? String == "interest_income" {
                        interestRecorded = fields["account_id"] as? String == "00000000-0000-4000-8000-000000000011"
                    }
                    var result = fields.merging([
                        "id": "00000000-0000-4000-8000-000000000031", "state": "posted",
                    ]) { _, fixtureValue in fixtureValue }
                    if fields["kind"] as? String == "transfer" { result["category_id"] = NSNull() }
                    if fields["quoted_rate"] as? String == "000.0900", fields["received_amount"] as? String == "17.95" {
                        result["quoted_rate"] = "0.09"
                        result["rate_comparison"] = [
                            "indicative_received_amount": "18.00", "difference": "-0.05", "mismatch": true,
                        ] as [String: Any]
                    }
                    reply = ("201 Created", Self.json(result))
                }
            } else {
                reply = ("400 Bad Request", "{}")
            }
        case "/v1/auth/email-verification/request" where value("Authorization") == "Bearer fixture-access":
            reply = ("202 Accepted", #"{"status":"accepted"}"#)
        case "/v1/accounts" where method == "POST" && verified && value("Authorization") == "Bearer fixture-access":
            let key = value("Idempotency-Key") ?? ""
            let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
            writes.append((key: key, body: body))
            if key.isEmpty || (writes.count > 1 && (key != writes[0].key || body != writes[0].body)) {
                reply = ("409 Conflict", "{}")
            } else if accountMode == .ambiguous && writes.count == 1 {
                reply = ("503 Unavailable", "{}")
            } else {
                let created = [
                    "id": "00000000-0000-4000-8000-000000000003",
                    "name": fields?["name"] as? String ?? "",
                    "account_type": fields?["account_type"] as? String ?? "",
                    "currency": fields?["currency"] as? String ?? "",
                    "status": "active",
                ]
                let opening = fields?["opening_balance"] as? [String: String]
                savedAccount = created.merging(["balance": opening?["amount"] ?? "0.00"]) { current, _ in current }
                reply = ("201 Created", Self.json(created))
            }
        case "/v1/auth/register" where payload?["email"] == "auth-test@example.invalid"
            && payload?["password"] == "A-synthetic-password-0123":
            seen.append("register")
            reply = ("202 Accepted", #"{"status":"accepted"}"#)
        case "/v1/auth/login":
            seen.append("login")
            reply = payload?["password"] == "A-synthetic-password-0123"
                ? ("200 OK", Self.grant(refresh: "fixture-first"))
                : ("401 Unauthorized", "{}")
        case "/v1/auth/refresh" where payload?["refresh_token"] == "fixture-first":
            seen.append("refresh")
            reply = refreshRejected ? ("401 Unauthorized", "{}") : ("200 OK", Self.grant(refresh: "fixture-rotated"))
        case "/v1/auth/logout" where payload?["refresh_token"]
            == (seen.contains("refresh") ? "fixture-rotated" : "fixture-first"):
            seen.append("logout")
            reply = ("204 No Content", "")
        default:
            seen.append("unexpected")
            reply = ("400 Bad Request", "{}")
        }
        let response = "HTTP/1.1 \(reply.0)\r\nContent-Type: application/json\r\nContent-Length: \(reply.1.utf8.count)\r\nConnection: close\r\n\r\n\(reply.1)"
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }

    private func recurrenceReply(method: String, path: String, key: String, body: Data) -> (String, String) {
        let ruleId = "00000000-0000-4000-8000-000000000041"
        let paymentId = "00000000-0000-4000-8000-000000000042"
        let rule: [String: Any] = [
            "id": ruleId, "amount": "19.40", "currency": "SEK", "cadence": "monthly",
            "starts_on": "2025-01-31", "ends_on": NSNull(), "time_zone": "Europe/Stockholm",
            "account_id": NSNull(), "category_id": NSNull(), "description": "Library membership",
            "state": rulePaused ? "paused" : "active", "paused_on": rulePaused ? "2025-02-28" as Any : NSNull(),
            "generated_through": "2025-02-28",
        ]
        let payment: [String: Any] = [
            "id": paymentId, "rule_id": ruleId, "scheduled_on": "2025-02-28", "due_on": paymentDue,
            "state": "planned", "amount": "19.40", "currency": "SEK", "account_id": NSNull(),
            "category_id": NSNull(), "description": "Library membership", "transaction_id": NSNull(),
        ]
        switch (method, path) {
        case ("GET", "/v1/recurring-rules?limit=50"):
            return ("200 OK", Self.json(["rules": [rule] + (extraRule.map { [$0] } ?? []), "next_cursor": NSNull()]))
        case ("GET", "/v1/recurring-occurrences?limit=50&state=planned"):
            if paymentRecorded && failReadAfterConfirm {
                failReadAfterConfirm = false
                return ("503 Unavailable", "{}")
            }
            return ("200 OK", Self.json(["occurrences": paymentRecorded ? [] : [payment],
                                         "next_cursor": pagedRecurrence ? "next" as Any : NSNull()]))
        case ("GET", "/v1/recurring-occurrences?limit=50&cursor=next&state=planned") where pagedRecurrence:
            occurrencePageAttempts += 1
            if occurrencePageAttempts == 1 { return ("503 Unavailable", "{}") }
            var next = payment
            next["id"] = "00000000-0000-4000-8000-000000000045"
            next["scheduled_on"] = "2025-03-31"
            next["due_on"] = "2025-03-31"
            return ("200 OK", Self.json(["occurrences": [next], "next_cursor": NSNull()]))
        case ("POST", "/v1/recurring-rules/\(ruleId)/pause"), ("POST", "/v1/recurring-rules/\(ruleId)/resume"):
            recurrenceCommands.append((path, key, body))
            rulePaused = path.hasSuffix("/pause")
            var updated = rule
            updated["state"] = rulePaused ? "paused" : "active"
            updated["paused_on"] = rulePaused ? "2025-02-28" as Any : NSNull()
            return ("200 OK", Self.json(updated))
        case ("POST", "/v1/recurring-rules"):
            guard !key.isEmpty, var created = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else {
                return ("400 Bad Request", "{}")
            }
            recurrenceCommands.append((path, key, body))
            created["id"] = "00000000-0000-4000-8000-000000000044"
            created["state"] = "active"
            created["paused_on"] = NSNull()
            created["generated_through"] = NSNull()
            extraRule = created
            return ("201 Created", Self.json(created))
        case ("PATCH", "/v1/recurring-rules/00000000-0000-4000-8000-000000000044"):
            guard let existing = extraRule, let changes = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else {
                return ("400 Bad Request", "{}")
            }
            recurrenceCommands.append((path, key, body))
            let updated = existing.merging(changes) { _, value in value }
            extraRule = updated
            return ("200 OK", Self.json(updated))
        case ("POST", "/v1/recurring-occurrences/\(paymentId)/postpone"), ("POST", "/v1/recurring-occurrences/\(paymentId)/skip"):
            guard !key.isEmpty, let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else {
                return ("400 Bad Request", "{}")
            }
            recurrenceCommands.append((path, key, body))
            if path.hasSuffix("/postpone"), let due = fields["due_on"] as? String { paymentDue = due }
            if path.hasSuffix("/skip") { paymentRecorded = true }
            return ("200 OK", Self.json(["id": paymentId, "scheduled_on": "2025-02-28", "due_on": paymentDue,
                                         "state": paymentRecorded ? "skipped" : "planned"]))
        case ("POST", "/v1/recurring-occurrences/\(paymentId)/confirm"):
            recurrenceCommands.append((path, key, body))
            guard !key.isEmpty, var actual = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else {
                return ("400 Bad Request", "{}")
            }
            if uncertainRecurrence {
                guard recurrenceCommands.count > 1 else { return ("503 Unavailable", "{}") }
                guard let first = recurrenceCommands.first, first.path == path, first.key == key, first.body == body else {
                    return ("409 Conflict", "{}")
                }
            }
            paymentRecorded = true
            actual["id"] = "00000000-0000-4000-8000-000000000043"
            actual["kind"] = "expense"
            actual["state"] = "posted"
            return ("201 Created", Self.json(actual))
        default: return ("404 Not Found", "{}")
        }
    }

    private func historyReply(_ path: String) -> (String, String) {
        let transferID = "00000000-0000-4000-8000-000000000033"
        let nextPage = path.contains("cursor=")
        let empty = path.contains("account_id=none")
        let item: [String: Any] = [
            "id": nextPage ? "00000000-0000-4000-8000-000000000034" : transferID,
            "state": "posted", "kind": nextPage ? "expense" : "transfer",
            "amount": "200.00", "currency": "SEK",
            "occurred_on": nextPage ? "2026-10-19" : "2026-10-20",
            "account_id": nextPage ? NSNull() : "00000000-0000-4000-8000-000000000011" as Any,
            "destination_account_id": nextPage ? NSNull() : "00000000-0000-4000-8000-000000000012" as Any,
            "received_amount": nextPage ? NSNull() : "18.00" as Any,
            "received_currency": nextPage ? NSNull() : "EUR" as Any,
            "description": nextPage ? "Fixture expense" : "Fixture transfer",
            "category_id": NSNull(),
        ]
        return ("200 OK", Self.json([
            "transactions": empty ? [] : [item],
            "next_cursor": empty || nextPage ? NSNull() : transferID as Any,
        ]))
    }

    private func savingsReply(method: String, path: String, key: String, body: Data) -> (String, String) {
        savingsPaths.append("\(method) \(path)")
        let route = path.split(separator: "?").first.map(String.init) ?? path
        if route.hasSuffix("/savings-forecast"), method == "GET" {
            let query = URLComponents(string: path)?.queryItems ?? []
            guard let start = query.first(where: { $0.name == "start_on" })?.value,
                  let end = query.first(where: { $0.name == "end_on" })?.value else {
                return ("400 Bad Request", "{}")
            }
            return ("200 OK", Self.json([
                "currency": "USD", "account_id": "00000000-0000-4000-8000-000000000012",
                "start_on": start, "end_on": end, "balance_as_of": start, "posted_balance": "101.07",
                "balance_assumption": "constant_posted_snapshot", "includes_prior_accrual": false,
                "partial_first_period": false,
                "terms": [
                    "effective_on": "2025-01-01", "payout_frequency": "daily", "capitalize": false,
                    "rate_basis": "nominal_annual", "day_count": "actual_calendar_year",
                    "balance_timing": "daily_close", "rounding": "period_end_half_even",
                ],
                "rate_segments": [[
                    "start_on": start, "end_on": end, "effective_on": "2025-01-01",
                    "nominal_annual_percent": "3.25", "days_in_year": 365,
                ]],
                "periods": [[
                    "start_on": start, "end_on": end, "projected_payout": "922337203685477580.07",
                    "exact_accrual_minor_units": ["numerator": "92233720368547758007", "denominator": "1"],
                ]],
            ]))
        }
        let versions = savingsVersions[route] ?? []
        if method == "GET" {
            return ("200 OK", Self.json(["versions": versions, "next_cursor": NSNull()]))
        }
        guard method == "POST", let fields = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] else {
            return ("400 Bad Request", "{}")
        }
        savingsConfigurations.append((path, body, key))
        let version = fields.merging(["id": "00000000-0000-4000-8000-000000000052"]) { _, id in id }
        savingsVersions[route] = versions + [version]
        return ("201 Created", Self.json(version))
    }

    private func browseReply(hasCursor: Bool) -> (String, String) {
        if accountMode == .needsVerification || accountMode == .ambiguous {
            return ("200 OK", Self.json(["accounts": savedAccount.map { [$0] } ?? [], "next_cursor": NSNull()]))
        }
        if accountMode == .browsingRecovery && listingPaths.count == 1 {
            return ("503 Unavailable", "{}")
        }
        let daily = [
            "id": "00000000-0000-4000-8000-000000000011", "name": "Everyday",
            "account_type": "normal", "currency": "SEK", "status": "active", "balance": interestRecorded ? "-8.09" : "-12.34",
        ]
        let savings = [
            "id": "00000000-0000-4000-8000-000000000012", "name": "Rainy day",
            "account_type": "savings", "currency": "USD", "status": "active", "balance": "101.07",
        ]
        let archived = [
            "id": "00000000-0000-4000-8000-000000000013", "name": "Previous account",
            "account_type": "normal", "currency": "EUR", "status": "archived",
            "balance": "92233720368547758.07",
        ]
        let cursor: Any = hasCursor ? NSNull() : "00000000-0000-4000-8000-000000000012"
        return ("200 OK", Self.json([
            "accounts": hasCursor ? [savings, archived] : [daily, savings], "next_cursor": cursor,
        ]))
    }

    private static func json(_ fields: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: fields) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    private static func grant(refresh: String) -> String {
        #"{"access_token":"fixture-access","refresh_token":"\#(refresh)","token_type":"Bearer","expires_in":3600,"refresh_expires_in":7200}"#
    }

    private enum FixtureError: Error { case listenerNotReady }
}

final class DashboardTests: XCTestCase {
    func testHomeSeparatesPostedBalancesAndPlanningByCurrency() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 8))
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        XCTAssertTrue(app.staticTexts["Total posted: SEK 20.00"].waitForExistence(timeout: 8))
        XCTAssertTrue(reveal("Posted balance: SEK 20.00", in: app))
        XCTAssertTrue(reveal("Pending payments: SEK 25.00", in: app))
        XCTAssertTrue(reveal("Funding difference (estimate): SEK -8.00", in: app))
        XCTAssertTrue(reveal("Posted balance: EUR 9.00", in: app))
        XCTAssertTrue(reveal("Known pending payments (incomplete): EUR 2.00", in: app))
        XCTAssertTrue(reveal("Known projected payments (incomplete): EUR 0.00", in: app))
        XCTAssertTrue(reveal("Funding difference unavailable", in: app))
        XCTAssertFalse(app.staticTexts["Funding difference (estimate): EUR 9.00"].exists)
    }

    func testInsightsLoadsCurrencySeparatedRealizedFlows() throws {
        let fixture = try AuthFixture()
        let app = fixture.launch(arguments: ["-AppleLocale", "en_US"])
        XCTAssertTrue(app.textFields["auth.email"].waitForExistence(timeout: 8))
        AuthFixture.submit(app, password: "A-synthetic-password-0123")
        let tab = app.tabBars.firstMatch.buttons["Insights"]
        XCTAssertTrue(tab.waitForExistence(timeout: 8))
        tab.tap()
        XCTAssertTrue(app.staticTexts["Realized income: SEK 23.00"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["Net flow: SEK 19.00"].exists)
        app.buttons["EUR"].tap()
        XCTAssertTrue(app.staticTexts["Realized income: EUR 0.00"].exists)
        XCTAssertFalse(app.staticTexts["Realized income: SEK 23.00"].exists)
    }

    private func reveal(_ label: String, in app: XCUIApplication) -> Bool {
        let text = app.staticTexts[label]
        for _ in 0..<4 {
            if text.exists { return true }
            app.swipeUp()
        }
        return text.exists
    }

}

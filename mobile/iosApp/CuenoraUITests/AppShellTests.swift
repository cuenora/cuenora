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
}

final class AuthFixture {
    private let queue = DispatchQueue(label: "org.cuenora.ios.tests.auth-fixture")
    private let listener: NWListener
    private var seen: [String] = []
    var requests: [String] { queue.sync { seen } }

    init() throws {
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
        let path = request.dropFirst().first
        let payload = (try? JSONSerialization.jsonObject(with: body)) as? [String: String]
        let reply: (String, String)
        switch path {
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
            reply = ("200 OK", Self.grant(refresh: "fixture-rotated"))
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

    private static func json(_ fields: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: fields) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }

    private static func grant(refresh: String) -> String {
        #"{"access_token":"fixture-access","refresh_token":"\#(refresh)","token_type":"Bearer","expires_in":3600,"refresh_expires_in":7200}"#
    }

    private enum FixtureError: Error { case listenerNotReady }
}

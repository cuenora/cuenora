import SwiftUI

@main
struct CuenoraApp: App {
    @MainActor private static let authentication = Authentication()

    var body: some Scene {
        WindowGroup {
            AuthenticationGate(authentication: Self.authentication)
        }
    }
}

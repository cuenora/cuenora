import CuenoraShared
import SwiftUI

@main
struct CuenoraApp: App {
    init() {
        // Keep the static shared module linked into the host for the Keychain test bundle.
        _ = SharedModule.shared
    }

    var body: some Scene {
        WindowGroup {
            AppShell()
        }
    }
}

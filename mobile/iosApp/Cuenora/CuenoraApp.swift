import SwiftUI

@main
struct CuenoraApp: App {
    @MainActor private static let authentication = Authentication()

    var body: some Scene {
        WindowGroup {
            AuthenticationGate(authentication: Self.authentication)
                .modifier(StartupTransition())
        }
    }
}

private struct StartupTransition: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsLaunchFrame = true

    func body(content: Content) -> some View {
        content.overlay {
            if showsLaunchFrame {
                ZStack {
                    Color("LaunchBackground")
                    Image("LaunchMark")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
                .accessibilityHidden(true)
                .allowsHitTesting(false)
                .transition(.opacity)
                .task {
                    guard !Task.isCancelled else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        showsLaunchFrame = false
                    }
                }
            }
        }
    }
}

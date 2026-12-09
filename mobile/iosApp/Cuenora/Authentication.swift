import CuenoraShared
import SwiftUI

@MainActor
final class Authentication: ObservableObject {
    @Published private(set) var presentation: IosAuthPresentation?
    @Published private(set) var signingOut = false
    @Published private(set) var firstAccount: FirstAccountModel?
    @Published private(set) var accounts: AccountsModel?
    @Published private(set) var recording: RecordingModel?
    @Published private(set) var history: TransactionHistoryModel?
    @Published private(set) var recurrence: RecurrenceModel?
    @Published private(set) var savings: SavingsModel?
    @Published private(set) var dashboard: DashboardModel?
    private(set) var formWasVisible = false
    private let native: IosAuthentication

    init() {
        native = Self.makeNative()
        native.observe { [weak self] value in
            guard let self else { return }
            switch value.state.phase {
            case .signedout: self.formWasVisible = true
            case .signedin, .renewing, .storageblocked: self.formWasVisible = false
            default: break
            }
            if value.state.phase != .signedin && value.state.phase != .renewing {
                self.signingOut = false
            }
            if let onboarding = value.onboarding {
                if self.firstAccount?.native !== onboarding {
                    self.firstAccount = FirstAccountModel(onboarding)
                }
            } else {
                self.firstAccount = nil
            }
            if let browser = value.accounts {
                if self.accounts?.native !== browser {
                    self.accounts?.clear()
                    self.accounts = AccountsModel(browser)
                }
            } else {
                self.accounts?.clear()
                self.accounts = nil
            }
            if let recorder = value.recording {
                if self.recording?.native !== recorder { self.recording = RecordingModel(recorder) }
            } else {
                self.recording = nil
            }
            if let history = value.history {
                if self.history?.native !== history {
                    self.history?.clear()
                    self.history = TransactionHistoryModel(history)
                }
            } else {
                self.history?.clear()
                self.history = nil
            }
            if let recurrence = value.recurrence {
                if self.recurrence?.native !== recurrence {
                    self.recurrence?.clear()
                    self.recurrence = RecurrenceModel(recurrence)
                }
            } else {
                self.recurrence?.clear()
                self.recurrence = nil
            }
            if let savings = value.savings {
                if self.savings?.native !== savings {
                    self.savings?.clear()
                    self.savings = SavingsModel(savings)
                }
            } else {
                self.savings?.clear()
                self.savings = nil
            }
            if let dashboard = value.dashboard {
                if self.dashboard?.native !== dashboard {
                    self.dashboard?.clear()
                    self.dashboard = DashboardModel(dashboard)
                }
            } else {
                self.dashboard?.clear()
                self.dashboard = nil
            }
            self.presentation = value
        }
    }

    func activate() { native.activate() }

    func submit(email: String, password: String, registering: Bool) {
        if registering {
            native.register(email: email, password: password)
        } else {
            native.login(email: email, password: password)
        }
    }

    func signOut() {
        guard presentation?.isSubmitting == false else { return }
        signingOut = true
        native.logout()
    }

    private static func makeNative() -> IosAuthentication {
        #if DEBUG && targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "--ui-test-auth-port") {
            guard arguments.indices.contains(index + 1),
                  let port = UInt16(arguments[index + 1]), port != 0 else {
                preconditionFailure("Authentication test requires a loopback port.")
            }
            return IosAuthentication(baseUrl: "http://127.0.0.1:\(port)")
        }
        #endif
        return IosAuthentication()
    }
}

struct AuthenticationGate: View {
    @ObservedObject var authentication: Authentication
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if let presentation = authentication.presentation {
                let phase = presentation.state.phase
                if phase == .signedout || (phase == .working && authentication.formWasVisible) {
                    AuthenticationForm(
                        state: presentation.state,
                        isSubmitting: presentation.isSubmitting || phase == .working,
                        submit: authentication.submit
                    )
                } else if phase == .signedin || phase == .renewing {
                    if authentication.signingOut {
                        ProgressView("Signing out…")
                    } else if let firstAccount = authentication.firstAccount,
                              let accounts = authentication.accounts,
                              let recording = authentication.recording,
                              let history = authentication.history,
                              let recurrence = authentication.recurrence,
                              let savings = authentication.savings,
                              let dashboard = authentication.dashboard {
                        SignedInFirstAccount(
                            model: firstAccount,
                            accounts: accounts,
                            recording: recording,
                            history: history,
                            recurrence: recurrence,
                            savings: savings,
                            dashboard: dashboard,
                            signOut: authentication.signOut,
                            renewing: phase == .renewing
                        )
                    } else {
                        ProgressView("Checking your account…")
                    }
                } else if phase == .storageblocked {
                    VStack(spacing: 20) {
                        CuenoraNotice(
                            title: "Secure storage unavailable",
                            message: "Unlock this device and remove the saved session before signing in again."
                        )
                        Button("Remove saved session", action: authentication.signOut)
                            .buttonStyle(.bordered)
                            .disabled(presentation.isSubmitting)
                    }
                    .padding(24)
                } else {
                    ProgressView("Checking your session…")
                }
            } else {
                ProgressView("Checking your session…")
            }
        }
        .onAppear(perform: authentication.activate)
        .onChange(of: scenePhase) { phase in
            if phase == .active { authentication.activate() }
        }
    }
}

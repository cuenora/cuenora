import CuenoraShared
import SwiftUI

@MainActor
final class FirstAccountModel: ObservableObject {
    @Published private(set) var presentation: IosOnboardingPresentation?
    let native: IosOnboarding

    init(_ native: IosOnboarding) {
        self.native = native
        native.observe { [weak self] value in self?.presentation = value }
    }
}

struct SignedInFirstAccount: View {
    @ObservedObject var model: FirstAccountModel
    let accounts: AccountsModel
    let recording: RecordingModel
    let history: TransactionHistoryModel
    let recurrence: RecurrenceModel
    let savings: SavingsModel
    let dashboard: DashboardModel
    @State private var enteredShell = false
    let signOut: () -> Void
    let renewing: Bool

    var body: some View {
        if enteredShell || model.presentation?.stage == .existing {
            AppShell(
                accounts: accounts,
                recording: recording,
                history: history,
                recurrence: recurrence,
                savings: savings,
                dashboard: dashboard,
                signOut: signOut,
                renewing: renewing,
                firstAccount: model.presentation?.stage == .empty ? { enteredShell = false } : nil
            )
        } else {
            FirstAccountScreen(
                state: model.presentation,
                actions: model.native,
                signOut: signOut,
                canSignOut: !renewing,
                dismiss: { enteredShell = true }
            )
        }
    }
}

private struct FirstAccountScreen: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focused: Field?
    @State private var token = ""
    @State private var draft = AccountDraft()
    @State private var zoneChoice = ZoneSelection.suggestedZone
    @State private var showZones = false

    let state: IosOnboardingPresentation?
    let actions: IosOnboarding
    let signOut: () -> Void
    let canSignOut: Bool
    let dismiss: () -> Void

    private enum Field { case token, name, amount }

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Image("AuthWordmark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 132)
                        .accessibilityLabel("Cuenora")
                    Spacer()
                    Button("Sign out", action: signOut)
                        .disabled(!canSignOut)
                        .accessibilityIdentifier("auth.signOut")
                }

                if let state {
                    VStack(alignment: .leading, spacing: 20) {
                        stage(state)
                        if let notice = feedback(state) {
                            Text(notice)
                                .foregroundStyle(theme.secondaryText)
                                .accessibilityIdentifier("onboarding.notice")
                        }
                    }
                    .disabled(state.isBusy)
                    if state.isBusy {
                        ProgressView("Working…")
                    }
                } else {
                    ProgressView("Checking your account…")
                }
            }
            .padding(24)
            .frame(maxWidth: 480, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(theme.canvas.ignoresSafeArea())
        .tint(theme.accent)
        .onChange(of: scenePhase) { phase in
            if phase == .background { token = "" }
        }
        .sheet(isPresented: $showZones) {
            ZoneSelection { chosen in
                zoneChoice = chosen
                showZones = false
            }
        }
    }

    @ViewBuilder
    private func stage(_ state: IosOnboardingPresentation) -> some View {
        switch state.stage {
        case .verify:
            heading("Verify your email")
            Text("Verify your email before creating an account.")
            action("Send verification email", id: "requestVerification", actions.requestVerification)
            Button("Check again", action: actions.load)
                .accessibilityIdentifier("onboarding.recheck")
            SecureField("Verification token", text: $token)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .privacySensitive()
                .focused($focused, equals: .token)
                .accessibilityIdentifier("onboarding.token")
            Button("Confirm token") {
                let submitted = token.trimmingCharacters(in: .whitespacesAndNewlines)
                token = ""
                focused = nil
                actions.confirmVerification(token: submitted)
            }
            .disabled(token.isEmpty)

        case .empty:
            heading("Add your first account")
            Text("Give it a name and a currency. You can add an opening balance if you already have money in it.")
            action("Add account", id: "add") {
                draft = AccountDraft()
                zoneChoice = ZoneSelection.suggestedZone
                actions.begin()
            }
            Button("Not now", action: dismiss)
                .accessibilityIdentifier("onboarding.defer")

        case .form:
            accountFields(state)

        case .review:
            heading("Review account")
            if let form = state.form {
                LabeledContentCompat(label: "Name", value: form.name.trimmingCharacters(in: .whitespacesAndNewlines))
                LabeledContentCompat(label: "Type", value: form.type == .normal ? "Normal" : "Savings")
                LabeledContentCompat(label: "Currency", value: form.currency.name)
                if let amount = form.openingBalanceAmount, let date = form.openingBalanceOccurredOn {
                    LabeledContentCompat(label: "Opening balance", value: "\(amount) \(form.currency.name)")
                        .accessibilityIdentifier("onboarding.reviewAmount")
                    LabeledContentCompat(label: "Opening date", value: date)
                } else {
                    Text("No opening balance")
                }
                action("Create account", id: "save") { actions.save(confirmed: state) }
            }
            Button("Edit", action: actions.edit)
            Button("Cancel", role: .cancel, action: actions.cancel)

        case .uncertain:
            heading("Check account creation")
            Text("We can’t confirm the result. Retry the original request to avoid creating a duplicate.")
            action("Retry original request", id: "retryWrite") { actions.save(confirmed: state) }

        case .complete:
            heading("Account created")
            action("Continue to Home", id: "continue", dismiss)

        case .failed:
            heading("Account setup is unavailable")
            action("Try again", id: "retryLoad", actions.load)

        default:
            ProgressView("Checking your account…")
        }
    }

    @ViewBuilder
    private func accountFields(_ state: IosOnboardingPresentation) -> some View {
        heading("Add account")
        Text("Account name")
            .font(CuenoraType.body)
            .accessibilityHidden(true)
        TextField("Account name", text: $draft.name)
            .textFieldStyle(.roundedBorder)
            .focused($focused, equals: .name)
            .accessibilityIdentifier("onboarding.name")

        Picker("Account type", selection: $draft.type) {
            Text("Normal").tag(AccountType.normal)
            Text("Savings").tag(AccountType.savings)
        }
        .accessibilityIdentifier("onboarding.type")
        Picker("Currency", selection: $draft.currency) {
            Text("SEK").tag(CuenoraShared.Currency.sek)
            Text("EUR").tag(CuenoraShared.Currency.eur)
            Text("USD").tag(CuenoraShared.Currency.usd)
        }
        .accessibilityIdentifier("onboarding.currency")

        Toggle("Add an opening balance", isOn: $draft.hasOpening)
            .accessibilityIdentifier("onboarding.opening")
            .onChange(of: draft.hasOpening) { _ in focused = nil }
        if draft.hasOpening {
            if let confirmed = state.confirmedZone, let zone = TimeZone(identifier: confirmed) {
                TextField("Opening balance", text: $draft.amount)
                    .textFieldStyle(.roundedBorder)
                    // Signed opening balances need the minus key on the on-screen keyboard.
                    .keyboardType(.numbersAndPunctuation)
                    .focused($focused, equals: .amount)
                    .accessibilityIdentifier("onboarding.amount")
                DatePicker("Opening date", selection: $draft.date, in: ...Date(), displayedComponents: .date)
                    .environment(\.calendar, Calendar(identifier: .gregorian))
                    .environment(\.timeZone, zone)
                Text("An opening balance isn’t income.")
                    .font(.footnote)
            } else if state.confirmedZone == nil {
                Text("Confirm your profile time zone before selecting an opening date.")
                Button {
                    focused = nil
                    showZones = true
                } label: {
                    Label {
                        if let zoneChoice {
                            Text(verbatim: zoneChoice)
                        } else {
                            Text("Choose a time zone")
                        }
                    } icon: {
                        Image(systemName: "globe")
                    }
                }
                .accessibilityIdentifier("onboarding.chooseZone")
                Button("Confirm time zone") {
                    guard let zoneChoice else { return }
                    focused = nil
                    actions.confirmZone(zone: zoneChoice)
                }
                .disabled(zoneChoice == nil)
                .accessibilityIdentifier("onboarding.confirmZone")
            } else {
                Text("This device can’t use your saved time zone. You can create the account without an opening balance.")
            }
        }

        action("Review account", id: "review") {
            focused = nil
            actions.review(form: draft.form(confirmedZone: state.confirmedZone))
        }
        .disabled(draft.hasOpening && state.confirmedZone.flatMap(TimeZone.init(identifier:)) == nil)
        Button("Cancel", role: .cancel, action: actions.cancel)
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(CuenoraType.heading)
            .foregroundStyle(CuenoraTheme(colorScheme).text)
            .accessibilityAddTraits(.isHeader)
    }

    private func action(_ title: LocalizedStringKey, id: String, _ perform: @escaping () -> Void) -> some View {
        let theme = CuenoraTheme(colorScheme)
        return Button(action: perform) {
            Text(title)
                .foregroundStyle(theme.actionText)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.actionFill)
        .accessibilityIdentifier("onboarding.\(id)")
    }

    private func feedback(_ state: IosOnboardingPresentation) -> LocalizedStringKey? {
        switch state.notice {
        case .mailaccepted: "If email can be sent, check your inbox for the next step."
        case .invalidchallenge: "The verification token is invalid or expired."
        case .invalidform:
            if state.issues.contains(where: { $0.field == "name" }) {
                "Check the account name and try again."
            } else {
                "Check the amount and date before continuing."
            }
        case .zonerequired: "Confirm your profile time zone before adding an opening date."
        case .networkunavailable: "Couldn’t connect. Check your connection and try again."
        case .accessdenied: "You don’t have access to complete this step."
        case .ratelimited: "Too many attempts. Try again later."
        case .serviceunavailable: "The service is temporarily unavailable."
        case .storageunavailable: "Secure storage is unavailable. Unlock the device and try again."
        default: nil
        }
    }
}

private struct AccountDraft {
    var name = ""
    var type: AccountType = .normal
    var currency: CuenoraShared.Currency = .sek
    var hasOpening = false
    var amount = ""
    var date = Date()

    func form(confirmedZone: String?) -> AccountForm {
        var day: String?
        if hasOpening, let zone = confirmedZone.flatMap(TimeZone.init(identifier:)) {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = zone
            formatter.dateFormat = "yyyy-MM-dd"
            day = formatter.string(from: date)
        }
        return AccountForm(
            name: name,
            type: type,
            currency: currency,
            openingBalanceAmount: hasOpening
                ? amount.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
                : nil,
            openingBalanceOccurredOn: day
        )
    }
}

struct LabeledContentCompat: View {
    let label: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.footnote)
            Text(verbatim: value).font(CuenoraType.body)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ZoneSelection: View {
    static var suggestedZone: String? {
        let identifier = TimeZone.current.identifier
        let selectable = identifier == "Etc/UTC" || TimeZone.knownTimeZoneIdentifiers.contains(identifier)
        return selectable ? identifier : nil
    }

    @State private var query = ""
    @Environment(\.dismiss) private var dismiss
    var title: LocalizedStringKey = "Profile time zone"
    let choose: (String) -> Void

    var body: some View {
        NativeNavigation {
            List(zones, id: \.self) { zone in
                Button(zone) { choose(zone) }
            }
            .searchable(text: $query)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var zones: [String] {
        let zones = Set(TimeZone.knownTimeZoneIdentifiers + ["Etc/UTC"]).sorted()
        return query.isEmpty ? zones : zones.filter { $0.localizedCaseInsensitiveContains(query) }
    }
}

import CuenoraShared
import SwiftUI

@MainActor
final class RecordingModel: ObservableObject {
    @Published private(set) var presentation: IosRecordingPresentation?
    let native: IosRecording
    private var activeRoute: UUID?
    private var detachedRoute: UUID?

    init(_ native: IosRecording) {
        self.native = native
        native.observe { [weak self] value in
            guard let self else { return }
            self.presentation = value
            if !value.isBusy, let detached = self.detachedRoute { self.detach(detached) }
        }
    }
    // WindowGroup shares one session/model, so only one scene may own a draft.
    func reserve(_ route: UUID) -> Bool {
        guard activeRoute == nil else { return false }
        activeRoute = route
        return true
    }

    func close(_ route: UUID) -> Bool {
        guard activeRoute == route else { return true }
        guard native.cancel() else { return false }
        activeRoute = nil
        detachedRoute = nil
        return true
    }

    func detach(_ route: UUID) {
        if !close(route) { detachedRoute = route }
    }
}

struct RecordingRoute: Identifiable {
    enum Kind { case income, expense, transfer }

    let kind: Kind
    let account: IosAccountRow?
    let id = UUID()
}

struct RecordingActions: View {
    var account: IosAccountRow?
    let open: (RecordingRoute) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if account?.isSavings != true {
                Button("Record income") { open(RecordingRoute(kind: .income, account: account)) }
                    .accessibilityIdentifier("recording.income")
            }
            Button("Record expense") { open(RecordingRoute(kind: .expense, account: account)) }
                .accessibilityIdentifier("recording.expense")
            Button("Record transfer") { open(RecordingRoute(kind: .transfer, account: account)) }
                .accessibilityIdentifier("recording.transfer")
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}

struct RecordingSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var model: RecordingModel
    let route: RecordingRoute
    @State private var draft: RecordingDraft
    @State private var zoneChoice: String?
    @State private var choosingZone = false
    @FocusState private var focused: Field?

    private enum Field { case amount, sentAmount, receivedAmount, quotedRate, description }

    init(model: RecordingModel, route: RecordingRoute) {
        self.model = model
        self.route = route
        _draft = State(initialValue: RecordingDraft(currency: route.account?.currency ?? "SEK",
                                                  account: route.account?.id))
        _zoneChoice = State(initialValue: ZoneSelection.suggestedZone)
    }

    var body: some View {
        let state = model.presentation
        let busy = state?.isBusy != false || state?.stage == .closed
        NativeNavigation {
            Form {
                if let state, state.stage != .closed {
                    if let notice = state.notice {
                        Section { Text(verbatim: notice).accessibilityIdentifier("recording.notice") }
                    }
                    content(state)
                        .disabled(busy)
                }
                if busy { ProgressView("Working…") }
            }
            .navigationTitle(title(state))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if state?.stage != .saved {
                        Button(state?.stage == .uncertain ? "Close" : "Cancel", action: close)
                            .accessibilityIdentifier("recording.cancel")
                            .disabled(busy)
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focused = nil }
                        .accessibilityIdentifier("recording.dismissKeyboard")
                }
            }
        }
        .tint(CuenoraTheme(colorScheme).accent)
        .interactiveDismissDisabled(busy)
        .onDisappear { model.detach(route.id) }
        .onAppear {
            if route.kind == .transfer { model.native.beginTransfer() }
            else { model.native.begin(income: route.kind == .income) }
        }
        .sheet(isPresented: $choosingZone) {
            ZoneSelection { chosen in
                zoneChoice = chosen
                choosingZone = false
            }
        }
    }

    private func close() {
        if model.close(route.id) { dismiss() }
    }

    @ViewBuilder
    private func content(_ state: IosRecordingPresentation) -> some View {
        switch state.stage {
        case .form:
            if let zone = state.confirmedZone.flatMap(TimeZone.init(identifier:)) {
                if state.isTransfer { transferFields(state, zone: zone) }
                else { fields(state, zone: zone) }
            }
        case .review:
            summary(state)
            Section {
                Button(state.isTransfer ? "Confirm transfer" : state.isIncome ? "Save income" : "Save expense") {
                    model.native.save(current: state)
                }
                    .accessibilityIdentifier("recording.save")
                Button("Edit", action: model.native.edit)
                    .accessibilityIdentifier("recording.edit")
            }
        case .uncertain:
            summary(state)
            Section {
                Button("Retry original request") { model.native.save(current: state) }
                    .accessibilityIdentifier("recording.retryWrite")
            } footer: {
                Text("Closing this screen keeps the original request available for recovery.")
            }
        case .saved:
            Section {
                Button("Done", action: close).accessibilityIdentifier("recording.done")
            }
        case .failed:
            Section {
                Button("Try again", action: model.native.retryLoad)
                    .accessibilityIdentifier("recording.retryLoad")
            }
        case .blocked:
            Section {
                if state.isVerified {
                    Button(zoneChoice ?? "Choose a profile time zone") { choosingZone = true }
                    if let zoneChoice {
                        Button("Confirm time zone") { model.native.confirmZone(zone: zoneChoice) }
                            .accessibilityIdentifier("recording.confirmZone")
                    }
                } else {
                    Button("Check verification again", action: model.native.retryLoad)
                }
            } header: {
                Text(state.isVerified ? "Profile time zone" : "Email verification")
            }
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private func fields(_ state: IosRecordingPresentation, zone: TimeZone) -> some View {
        let eligibleAccounts = state.accounts.filter { $0.currency == draft.currency }
        let selectedAccount = eligibleAccounts.first { $0.id == draft.account }
        let calendar = businessCalendar(zone)
        Section {
            TextField("Amount", text: $draft.amount)
                .keyboardType(.decimalPad)
                .focused($focused, equals: .amount)
                .accessibilityIdentifier("recording.amount")
            Picker("Currency", selection: $draft.currency) {
                ForEach(["SEK", "EUR", "USD"], id: \.self) { Text(verbatim: $0).tag($0) }
            }
            .onChange(of: draft.currency) { _ in draft.account = nil }
            .accessibilityIdentifier("recording.currency")
            DatePicker("Business date", selection: $draft.date, displayedComponents: .date)
                .environment(\.calendar, calendar)
                .environment(\.timeZone, zone)
                .accessibilityIdentifier("recording.date")
            TextField("Description (optional)", text: $draft.description)
                .focused($focused, equals: .description)
                .accessibilityIdentifier("recording.description")
            Picker("Category", selection: $draft.category) {
                Text("No category").tag(String?.none)
                ForEach(state.categories, id: \.id) { Text(verbatim: $0.name).tag(Optional($0.id)) }
            }
            .accessibilityIdentifier("recording.category")
            Picker("Account", selection: Binding(
                get: { selectedAccount?.id },
                set: { draft.account = $0 }
            )) {
                Text("No account assigned").tag(String?.none)
                ForEach(eligibleAccounts, id: \.id) { Text(verbatim: $0.name).tag(Optional($0.id)) }
            }
            .accessibilityIdentifier("recording.account")
        } header: {
            Text("Activity details")
        } footer: {
            Text("Business date is the day this happened in your confirmed profile time zone.")
        }

        if selectedAccount == nil {
            Section {
                CuenoraNotice(
                    title: state.isIncome ? "Included in income reports" : "Included in spending reports",
                    message: "No account balance will change."
                )
            }
        }
        if state.accountsUnavailable || state.categoriesUnavailable || (draft.account != nil && selectedAccount == nil) {
            Section {
                if state.accountsUnavailable { Text("Accounts unavailable. You can continue without an account.") }
                if state.categoriesUnavailable { Text("Categories unavailable. You can continue without a category.") }
                if draft.account != nil && selectedAccount == nil { Text("The original account is not eligible. Choose an account or review as unassigned.") }
            }
        }
        if !state.issues.isEmpty {
            Section("Check the details") {
                ForEach(Array(state.issues.enumerated()), id: \.offset) { _, issue in
                    Text(validationMessage(issue)).accessibilityIdentifier("recording.validation.\(issue.field)")
                }
            }
        }
        Section {
            Button(state.isIncome ? "Review income" : "Review expense") {
                focused = nil
                let description = draft.description.trimmingCharacters(in: .whitespacesAndNewlines)
                model.native.review(
                    current: state, currency: draft.currency,
                    amount: draft.amount.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."),
                    date: wireDate(draft.date, calendar: calendar),
                    description: description.isEmpty ? nil : description,
                    accountId: selectedAccount?.id, categoryId: draft.category
                )
            }
            .accessibilityIdentifier("recording.review")
        }
    }

    @ViewBuilder
    private func transferFields(_ state: IosRecordingPresentation, zone: TimeZone) -> some View {
        let calendar = businessCalendar(zone)
        let accounts = state.accounts
        let source = accounts.first { $0.id == draft.account }
        let destinations = accounts.filter { $0.id != source?.id }
        let destination = destinations.first { $0.id == draft.destinationAccount }
        Section {
            Text("Record a transfer you made outside Cuenora.")
            Picker("From account", selection: Binding(
                get: { source?.id },
                set: { newSource in
                    draft.account = newSource
                    if draft.destinationAccount == newSource { draft.destinationAccount = nil }
                }
            )) {
                Text("Choose source account").tag(String?.none)
                ForEach(accounts, id: \.id) { account in
                    Text("\(account.name) (\(account.currency ?? ""))").tag(Optional(account.id))
                }
            }
            .accessibilityIdentifier("recording.transfer.source")
            Picker("To account", selection: Binding(get: { destination?.id }, set: { draft.destinationAccount = $0 })) {
                Text("Choose destination account").tag(String?.none)
                ForEach(destinations, id: \.id) { account in
                    Text("\(account.name) (\(account.currency ?? ""))").tag(Optional(account.id))
                }
            }
            .accessibilityIdentifier("recording.transfer.destination")
            if accounts.count < 2 { Text("A transfer needs two distinct active accounts.") }
            if state.accountsUnavailable { Text("Accounts could not be loaded. Cancel and retry before recording a transfer.") }
            TextField("Amount sent (\(source?.currency ?? "source currency"))", text: $draft.amount)
                .keyboardType(.decimalPad)
                .focused($focused, equals: .sentAmount)
                .accessibilityIdentifier("recording.transfer.sentAmount")
            TextField("Amount received\(destination?.currency.map { " (\($0))" } ?? "")", text: $draft.receivedAmount)
                .keyboardType(.decimalPad)
                .focused($focused, equals: .receivedAmount)
                .accessibilityIdentifier("recording.transfer.receivedAmount")
            TextField("Reference rate (optional)", text: $draft.quotedRate)
                .keyboardType(.decimalPad)
                .focused($focused, equals: .quotedRate)
                .accessibilityIdentifier("recording.transfer.quotedRate")
            if let destination {
                Text("\(destination.currency ?? "Destination currency") received per 1 \(source?.currency ?? "source currency") sent.")
            } else {
                Text("Choose two distinct active accounts. No rate is required when both amounts are entered.")
            }
            DatePicker("Business date", selection: $draft.date, displayedComponents: .date)
                .environment(\.calendar, calendar)
                .environment(\.timeZone, zone)
                .accessibilityIdentifier("recording.transfer.date")
            TextField("Description (optional)", text: $draft.description)
                .focused($focused, equals: .description)
                .accessibilityIdentifier("recording.transfer.description")
            Text("Both recorded balances change together. Transfers are not income or spending; Cuenora does not execute payments.")
        } header: {
            Text("Transfer details")
        } footer: {
            Text("Business date is the day this happened in your confirmed profile time zone.")
        }

        if !state.issues.isEmpty {
            Section("Check the details") {
                ForEach(Array(state.issues.enumerated()), id: \.offset) { _, issue in
                    Text(validationMessage(issue, transfer: true)).accessibilityIdentifier("recording.validation.\(issue.field)")
                }
            }
        }
        Section {
            Button("Review transfer") {
                focused = nil
                let description = draft.description.trimmingCharacters(in: .whitespacesAndNewlines)
                let quote = canonicalAmount(draft.quotedRate)
                model.native.reviewTransfer(
                    current: state,
                    amount: canonicalAmount(draft.amount),
                    receivedAmount: canonicalAmount(draft.receivedAmount),
                    date: wireDate(draft.date, calendar: calendar),
                    description: description.isEmpty ? nil : description,
                    accountId: source?.id,
                    destinationAccountId: destination?.id,
                    quotedRate: quote.isEmpty ? nil : quote
                )
            }
            .accessibilityIdentifier("recording.transfer.review")
        }
    }

    @ViewBuilder
    private func summary(_ state: IosRecordingPresentation) -> some View {
        if state.isTransfer {
            transferSummary(state)
        } else {
            Section("Activity details") {
                LabeledContentCompat(label: "Type", value: state.isIncome ? "Income" : "Expense")
                    .accessibilityIdentifier("recording.summaryKind")
                LabeledContentCompat(label: "Amount", value: "\(state.currency) \(state.amount.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? "."))")
                LabeledContentCompat(label: "Business date", value: state.date)
                if let description = state.draftDescription {
                    LabeledContentCompat(label: "Description", value: description)
                }
                LabeledContentCompat(label: "Category", value: choiceName(state.categoryId, in: state.categories,
                                                                         missing: "No category", linked: "Selected category"))
                LabeledContentCompat(label: "Account", value: choiceName(state.accountId, in: state.accounts,
                                                                        missing: "No account assigned", linked: "Linked account"))
                if state.accountId == nil { Text("No account balance will change.") }
            }
        }
    }

    @ViewBuilder
    private func transferSummary(_ state: IosRecordingPresentation) -> some View {
        let receivedCurrency = state.receivedCurrency ?? ""
        let rateExplanation = rateExplanation(state)
        Section("Transfer details") {
            LabeledContentCompat(label: "From account", value: choiceName(state.accountId, in: state.accounts, missing: "Selected source", linked: "Selected source"))
            LabeledContentCompat(label: "Amount sent", value: "\(state.currency) \(localizedDecimal(state.amount))")
            LabeledContentCompat(label: "To account", value: choiceName(state.destinationAccountId, in: state.accounts, missing: "Selected destination", linked: "Selected destination"))
            LabeledContentCompat(label: "Amount received", value: "\(receivedCurrency) \(localizedDecimal(state.receivedAmount ?? ""))")
            LabeledContentCompat(label: "Business date", value: state.date)
            if let description = state.draftDescription { LabeledContentCompat(label: "Description", value: description) }
            if let quote = state.quotedRate {
                LabeledContentCompat(label: "Recorded rate", value: "\(localizedDecimal(quote)) \(receivedCurrency) per \(state.currency)")
                    .accessibilityIdentifier("recording.transfer.recordedRate")
            }
            Text("Both recorded account balances change together. This transfer does not count as income or spending.")
            if let rateExplanation {
                if state.rateMismatch {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Rate discrepancy").accessibilityAddTraits(.isHeader)
                        Text(verbatim: rateExplanation)
                            .accessibilityIdentifier("recording.transfer.rateWarning")
                    }
                } else {
                    Text(rateExplanation).accessibilityIdentifier("recording.transfer.rateExplanation")
                }
            }
        }
    }

    private func localizedDecimal(_ value: String) -> String {
        value.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
    }

    private func rateExplanation(_ state: IosRecordingPresentation) -> String? {
        guard let indicative = state.indicativeReceivedAmount, let actual = state.receivedAmount,
              let difference = state.rateDifference, let currency = state.receivedCurrency else { return nil }
        let sign = state.rateMismatch && !difference.hasPrefix("-") ? "+" : ""
        return "The recorded rate implies \(localizedDecimal(indicative)) \(currency); "
            + "the confirmed received amount is \(localizedDecimal(actual)) \(currency) "
            + "(difference: \(sign)\(localizedDecimal(difference)) \(currency)). The confirmed amounts will be recorded."
    }

    private func choiceName(_ id: String?, in choices: [IosRecordingChoice], missing: String, linked: String) -> String {
        guard let id else { return missing }
        return choices.first { $0.id == id }?.name ?? "\(linked) · …\(id.suffix(8))"
    }

    private func title(_ state: IosRecordingPresentation?) -> String {
        switch state?.stage {
        case .review where state?.isTransfer == true: "Review transfer"
        case .review: state?.isIncome == true ? "Review income" : "Review expense"
        case .uncertain: "Resolve original request"
        case .saved: state?.isTransfer == true ? "Transfer recorded" : "Activity recorded"
        default: route.kind == .transfer ? "Record transfer" : route.kind == .income ? "Record income" : "Record expense"
        }
    }

    private func validationMessage(_ issue: ValidationIssue, transfer: Bool = false) -> LocalizedStringKey {
        switch issue.field {
        case "amount": "Enter a positive amount with up to two decimal places."
        case "receivedAmount": "Enter a positive received amount with up to two decimal places. Same-currency amounts must match."
        case "quotedRate": "Enter a positive reference rate with up to 12 decimal places."
        case "accountId" where transfer, "destinationAccountId": "Choose two distinct active accounts."
        case "occurredOn": "Choose a valid business date that is not in the future."
        case "description": "Check the description and try again."
        case "accountId": "Choose an eligible account or leave the entry unassigned."
        case "categoryId": "Choose an applicable category or leave it unassigned."
        default: "Check the activity details and try again."
        }
    }

    private func businessCalendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    private func wireDate(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func canonicalAmount(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
    }
}

private struct RecordingDraft {
    var amount = ""
    var currency: String
    var account: String?
    var destinationAccount: String?
    var receivedAmount = ""
    var quotedRate = ""
    var date = Date()
    var description = ""
    var category: String?
}

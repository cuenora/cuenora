import CuenoraShared
import SwiftUI

@MainActor
final class SavingsModel: ObservableObject {
    @Published private(set) var state: SavingsState?
    let native: IosSavings

    init(_ native: IosSavings) {
        self.native = native
        native.observe { [weak self] value in self?.state = value }
    }

    func clear() { state = nil }
}

struct SavingsOverview: View {
    @ObservedObject var accounts: AccountsModel
    let model: SavingsModel
    @Environment(\.locale) private var locale

    var body: some View {
        let state = accounts.presentation
        let rows = state?.rows.filter(\.isSavings) ?? []
        List {
            Section {
                Text("Savings balances are already included in Accounts. Interest estimates are separate.")
                if state?.canLoadMore == true {
                    Text("Load all accounts for complete savings totals.").foregroundStyle(.secondary)
                }
            }

            ForEach(["SEK", "EUR", "USD"], id: \.self) { currency in
                let group = rows.filter { $0.currency == currency }
                if !group.isEmpty {
                    Section {
                        ForEach(group, id: \.id) { row in
                            NavigationLink {
                                SavingsDetail(accounts: accounts, model: model, row: row)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: row.name)
                                    Text(verbatim: row.localizedBalance(locale)).foregroundStyle(.secondary)
                                    if row.isArchived { Text("Archived").font(.caption) }
                                }
                            }
                            .accessibilityIdentifier("savings.row.\(row.id)")
                        }
                    } header: {
                        let amount = model.native.recordedTotal(rows: group, currency: currency)
                            .replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
                        if state?.canLoadMore == true {
                            Text("Partial recorded savings · \(currency) \(amount)")
                        } else {
                            Text("Recorded savings · \(currency) \(amount)")
                        }
                    }
                }
            }

            if state?.failure != nil {
                CuenoraNotice(title: "Savings unavailable", message: "Try reading your accounts again.")
                Button("Try again", action: accounts.native.retry)
            } else if state?.isBusy == true || state?.hasLoaded != true {
                ProgressView("Loading savings…")
            } else if state?.canLoadMore == true {
                Button("Load more accounts", action: accounts.native.loadMore)
            } else if rows.isEmpty {
                Text("No savings accounts yet.")
            }
        }
        .navigationTitle("Savings")
        .onAppear(perform: accounts.native.loadIfNeeded)
        .refreshable { await accounts.refresh() }
    }
}

struct SavingsDetail: View {
    @ObservedObject var accounts: AccountsModel
    @ObservedObject var model: SavingsModel
    let row: IosAccountRow
    @Environment(\.locale) private var locale
    @State private var draft: Draft?
    @State private var validation: LocalizedStringKey?
    @State private var effectiveOn = ""
    @State private var frequency = ""
    @State private var capitalization = ""
    @State private var rate = ""
    @State private var forecastStart = ""
    @State private var forecastEnd = ""
    @State private var receivedOn = ""
    @State private var receivingID = ""
    @State private var amount = ""
    @State private var note = ""
    @FocusState private var editing: String?

    private enum Draft { case terms, rate, receipt }
    private var native: IosSavings { model.native }
    private var state: SavingsState? {
        guard let value = model.state, let account = value.account,
              native.accountIdentity(value: account.id) == row.id else { return nil }
        return value
    }

    var body: some View {
        List {
            Section("Recorded balance") {
                if let current = accounts.presentation?.rows.first(where: { $0.id == row.id }) {
                    Text(verbatim: current.localizedBalance(locale))
                        .font(CuenoraType.accountBalance)
                        .accessibilityIdentifier("savings.postedBalance")
                } else if accounts.presentation?.isBusy == true {
                    ProgressView("Refreshing recorded balance…")
                } else {
                    Text("Recorded balance unavailable.")
                    Button("Refresh balance", action: accounts.refreshFromButton)
                }
            }

            if let state {
                if state.busy { ProgressView("Working…") }
                if let notice = state.notice {
                    Text(verbatim: notice).accessibilityIdentifier("savings.notice")
                    if state.stage == .browsing {
                        Button("Refresh savings", action: native.reload).disabled(state.busy)
                    }
                }
                if let validation {
                    Text(validation).accessibilityIdentifier("savings.validation")
                }

                switch state.stage {
                case .review, .uncertain:
                    if let action = state.action { review(action, state: state) }
                case .saved:
                    Button("Refresh savings", action: native.reload).accessibilityIdentifier("savings.reload")
                case .failed, .blocked:
                    Button("Try again", action: native.reload).accessibilityIdentifier("savings.reload")
                case .browsing:
                    if let draft {
                        editor(draft, state: state)
                    } else {
                        termsAndRates(state)
                        forecast(state)
                        if !row.isArchived {
                            Section("Actual interest") {
                                Text("Record what the bank credited, even if it differs from an estimate.")
                                Button("Record credited interest") { begin(.receipt) }
                                    .accessibilityIdentifier("savings.recordReceipt")
                                    .disabled(state.receivingAccounts.isEmpty || state.busy)
                                if state.receivingAccounts.isEmpty {
                                    Button("Refresh receiving accounts", action: native.reload).disabled(state.busy)
                                }
                            }
                        }
                    }
                default:
                    if !state.busy { ProgressView("Loading savings…") }
                }
            } else {
                ProgressView("Loading savings…")
            }
        }
        .navigationTitle(row.name)
        .toolbar {
            ToolbarItem(placement: .keyboard) {
                Button("Done") { editing = nil }.accessibilityIdentifier("savings.keyboardDone")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { native.open(row: row) }
        .onDisappear { if state?.stage == .review { native.edit() } }
        .onChange(of: state?.stage) { stage in
            if stage == .saved { draft = nil; validation = nil }
        }
    }

    @ViewBuilder
    private func termsAndRates(_ state: SavingsState) -> some View {
        Section("Interest terms history") {
            if state.terms.isEmpty { Text("No interest terms recorded.") }
            ForEach(state.terms, id: \.id) { version in
                Text("\(date(version.terms.effectiveOn)) · \(frequencyName(version.terms.payoutFrequency))")
                Text(version.terms.capitalize ? "Projected payouts are reinvested" : "Projected payouts are not reinvested")
                    .foregroundStyle(.secondary)
            }
            if state.termsCursor != nil {
                Button("Load more terms", action: native.moreTerms).disabled(state.busy)
            }
            if !row.isArchived {
                Button("Add interest terms") { begin(.terms) }
                    .disabled(state.busy)
                    .accessibilityIdentifier("savings.addTerms")
            }
        }
        Section("Nominal annual rate history") {
            if state.rates.isEmpty { Text("No nominal annual rates recorded.") }
            ForEach(state.rates, id: \.id) { version in
                Text("\(date(version.rate.effectiveOn)) · \(localized(version.rate.nominalAnnualPercent))% nominal annual")
            }
            if state.ratesCursor != nil {
                Button("Load more rates", action: native.moreRates).disabled(state.busy)
            }
            if !row.isArchived {
                Button("Add nominal annual rate") { begin(.rate) }
                    .disabled(state.busy)
                    .accessibilityIdentifier("savings.addRate")
            }
        }
    }

    @ViewBuilder
    private func forecast(_ state: SavingsState) -> some View {
        Section("Forecast · not recorded") {
            if let estimate = state.estimate, date(estimate.start) == forecastStart, date(estimate.end) == forecastEnd {
                Text("Estimate only. No money or income has been posted.")
                    .accessibilityIdentifier("savings.estimate")
                Text("Uses the \(estimate.currency.name) \(localized(native.amountText(value: estimate.postedBalance))) recorded balance as of \(date(estimate.balanceAsOf)), held constant before projected reinvestment. No prior accrual is included.")
                Text("\(frequencyName(estimate.terms.payoutFrequency)) payouts; \(estimate.terms.capitalize ? "reinvestment included" : "no reinvestment"). Actual calendar days, daily closing balance, and half-even rounding at payout.")
                if estimate.partialFirstPeriod { Text("The first period is partial.") }
                ForEach(estimate.periods, id: \.start) { period in
                    VStack(alignment: .leading) {
                        Text("\(date(period.start)) – \(date(period.end))").foregroundStyle(.secondary)
                        if let payout = period.projectedPayout {
                            Text("Projected payout: \(estimate.currency.name) \(localized(payout))")
                                .accessibilityIdentifier("savings.projectedPayout")
                        } else {
                            Text("No payout in this interval.")
                        }
                    }
                }
                DisclosureGroup("Calculation details") {
                    ForEach(estimate.rates, id: \.start) { rate in
                        Text("\(date(rate.start)) – \(date(rate.end)): \(localized(rate.nominalAnnualPercent))% nominal annual · \(rate.daysInYear) days/year")
                    }
                    ForEach(estimate.periods, id: \.start) { period in
                        Text("\(date(period.start)) – \(date(period.end)): \(period.accrual.numerator)/\(period.accrual.denominator) unrounded minor units")
                            .font(.footnote)
                    }
                }
            } else if !state.busy {
                Text("No estimate available.")
            }

            dateField("Start date (YYYY-MM-DD)", value: $forecastStart, id: "savings.forecastStart")
            dateField("End date (YYYY-MM-DD)", value: $forecastEnd, id: "savings.forecastEnd")
            Button("Calculate estimate") {
                editing = nil
                native.forecast(start: forecastStart, end: forecastEnd)
            }
            .disabled(state.busy || forecastStart.isEmpty || forecastEnd.isEmpty)
            .accessibilityIdentifier("savings.calculate")
        }
    }

    @ViewBuilder
    private func editor(_ draft: Draft, state: SavingsState) -> some View {
        Section {
            switch draft {
            case .terms:
                dateField("Effective date (YYYY-MM-DD)", value: $effectiveOn, id: "savings.effectiveOn")
                Picker("Payout frequency", selection: $frequency) {
                    Text("Select a frequency").tag("")
                    ForEach(["daily", "monthly", "quarterly", "annual"], id: \.self) { value in
                        Text(frequencyName(value)).tag(value)
                    }
                }.pickerStyle(.menu).accessibilityIdentifier("savings.frequency")
                Picker("Forecast capitalization", selection: $capitalization) {
                    Text("Choose how to treat payouts").tag("")
                    Text("Reinvest projected payouts").tag("reinvest")
                    Text("Do not reinvest").tag("exclude")
                }.pickerStyle(.menu).accessibilityIdentifier("savings.capitalization")
                Text("Nominal annual rate basis; actual calendar days; daily closing balance; half-even rounding at payout.")
            case .rate:
                dateField("Effective date (YYYY-MM-DD)", value: $effectiveOn, id: "savings.effectiveOn")
                TextField("Nominal annual percent", text: $rate)
                    .keyboardType(.decimalPad).focused($editing, equals: "savings.rate")
                    .accessibilityIdentifier("savings.rate")
                Text("Use the bank’s nominal annual rate, not its effective yield.")
            case .receipt:
                Picker("Receiving account", selection: $receivingID) {
                    Text("Select the account credited").tag("")
                    ForEach(state.receivingAccounts, id: \.id) { account in
                        Text("\(account.name.value) · \(account.currency.name)")
                            .tag(native.accountIdentity(value: account.id))
                    }
                }.pickerStyle(.menu).accessibilityIdentifier("savings.receiver")
                TextField("Actual credited amount", text: $amount)
                    .keyboardType(.decimalPad).focused($editing, equals: "savings.amount")
                    .accessibilityIdentifier("savings.amount")
                dateField("Credit date (YYYY-MM-DD)", value: $receivedOn, id: "savings.receivedOn")
                TextField("Note (optional)", text: $note).focused($editing, equals: "savings.note")
            }

            Button("Review") {
                editing = nil
                let valid: Bool
                switch draft {
                case .terms:
                    valid = !capitalization.isEmpty && native.reviewTerms(
                        effectiveOn: effectiveOn, frequency: frequency, capitalize: capitalization == "reinvest"
                    )
                case .rate:
                    valid = native.reviewRate(effectiveOn: effectiveOn, percent: exact(rate))
                case .receipt:
                    let receiver = state.receivingAccounts.first { native.accountIdentity(value: $0.id) == receivingID }
                    valid = receiver.map {
                        native.reviewReceipt(receiver: $0.id, amount: exact(amount), date: receivedOn, description: note)
                    } ?? false
                }
                validation = valid ? nil : "Check the selected options and entered values before reviewing."
            }.accessibilityIdentifier("savings.review")
            Button("Cancel") { draftCancelled() }
        } header: {
            switch draft {
            case .terms: Text("New interest terms")
            case .rate: Text("New nominal annual rate")
            case .receipt: Text("Actual interest receipt")
            }
        }
    }

    @ViewBuilder
    private func review(_ action: SavingsAction, state: SavingsState) -> some View {
        Section(state.stage == .uncertain ? "Original request" : "Review before saving") {
            if let terms = action as? SavingsActionTerms {
                Text("Effective \(date(terms.command.effectiveOn)) · \(frequencyName(terms.command.payoutFrequency)) payouts")
                Text(terms.command.capitalize ? "Reinvest projected payouts" : "Do not reinvest projected payouts")
                Text("Adds an effective-dated version. Does not change recorded balances.")
            } else if let rate = action as? SavingsActionRate {
                Text("Effective \(date(rate.command.effectiveOn)) · \(localized(rate.command.nominalAnnualPercent))% nominal annual")
                Text("Adds a rate version. Does not change historical receipts or recorded balances.")
            } else if let receipt = action as? SavingsActionReceipt {
                LabeledContentCompat(label: "Actual credit", value: "\(receipt.currency.name) \(localized(receipt.amount))")
                LabeledContentCompat(label: "Credit date", value: receipt.occurredOn)
                LabeledContentCompat(label: "Receiving account", value: accountName(receipt.account, in: state))
                if let note = receipt.description_ { LabeledContentCompat(label: "Note", value: note) }
                Text("Only the receiving account is credited. This records actual interest income, not a forecast.")
            }
            if !(action is SavingsActionReceipt) {
                LabeledContentCompat(label: "Savings account", value: accountName(action.account, in: state))
            }
            if state.stage == .uncertain {
                Button("Retry original request", action: native.confirm).accessibilityIdentifier("savings.retryOriginal")
                    .disabled(state.busy)
            } else {
                Button(action is SavingsActionReceipt ? "Confirm credited interest" : "Save version", action: native.confirm)
                    .accessibilityIdentifier("savings.confirm").disabled(state.busy)
                Button("Edit", action: native.edit).disabled(state.busy)
            }
        }
    }

    private func begin(_ mode: Draft) {
        effectiveOn = ""; frequency = ""; capitalization = ""; rate = ""
        receivedOn = ""; receivingID = ""; amount = ""; note = ""
        validation = nil
        draft = mode
    }

    private func draftCancelled() {
        editing = nil
        validation = nil
        draft = nil
    }

    private func dateField(_ title: LocalizedStringKey, value: Binding<String>, id: String) -> some View {
        TextField(title, text: value)
            .keyboardType(.numbersAndPunctuation)
            .focused($editing, equals: id)
            .accessibilityIdentifier(id)
    }

    private func accountName(_ id: AccountId, in state: SavingsState) -> String {
        let identity = native.accountIdentity(value: id)
        return state.receivingAccounts.first { $0.id == id }?.name.value
            ?? accounts.presentation?.rows.first { $0.id == identity }?.name
            ?? identity
    }

    private func date(_ value: BusinessDate) -> String { native.dateText(value: value) }
    private func localized(_ value: String) -> String {
        value.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
    }
    private func exact(_ value: String) -> String {
        value.replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
    }
    private func frequencyName(_ value: String) -> String {
        switch value {
        case "daily": String(localized: "Daily")
        case "monthly": String(localized: "Monthly")
        case "quarterly": String(localized: "Quarterly")
        default: String(localized: "Annual")
        }
    }
}

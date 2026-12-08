import CuenoraShared
import SwiftUI

@MainActor
final class TransactionHistoryModel: ObservableObject {
    @Published private(set) var state: IosHistoryPresentation?
    let native: IosHistory

    init(_ native: IosHistory) {
        self.native = native
        native.observe { [weak self] value in self?.state = value }
    }

    func clear() { state = nil }

    func refresh() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            native.refresh(onFinished: { continuation.resume() })
        }
    }

    func label(for id: String?) -> String {
        guard let id else { return "Unassigned" }
        return state?.accounts.first { $0.id == id }?.name ?? "Linked account"
    }
}

struct TransactionHistoryScreen: View {
    @ObservedObject var model: TransactionHistoryModel
    let record: (RecordingRoute) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var showFilters = false

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        let state = model.state
        List {
            VStack(alignment: .leading, spacing: 12) {
                Text("Recorded activity")
                    .font(CuenoraType.heading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("destination.transactions")
                RecordingActions(open: record)
                Button {
                    showFilters = true
                } label: {
                    Label("Filters", systemImage: "line.3.horizontal.decrease")
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("history.filters")
                .disabled(state == nil || state?.failure == .accessdenied)
                if let filters = state?.filters {
                    filterSummary(filters).font(.footnote).foregroundStyle(theme.secondaryText)
                }
            }
            .listRowBackground(theme.canvas)

            ForEach(sections(state?.rows ?? []), id: \.date) { section in
                Section {
                    ForEach(section.rows, id: \.id) { row in
                        TransactionHistoryRow(
                            row: row, account: model.label(for: row.account),
                            destination: row.destination.map { model.label(for: $0) },
                            category: state?.categories.first { $0.id == row.category }?.name
                        )
                        .listRowBackground(theme.canvas)
                    }
                } header: {
                    Text(section.date).accessibilityAddTraits(.isHeader)
                }
            }
            status(state).listRowBackground(theme.canvas)
        }
        .listStyle(.plain)
        .navigationTitle("Transactions")
        .refreshable { await model.refresh() }
        .onAppear(perform: model.native.loadIfNeeded)
        .sheet(isPresented: $showFilters) {
            if let filters = model.state?.filters {
                TransactionFilterSheet(model: model, filters: filters)
            }
        }
        .onChange(of: state?.failure == .accessdenied || state == nil) { unavailable in
            if unavailable { showFilters = false }
        }
    }

    @ViewBuilder
    private func status(_ state: IosHistoryPresentation?) -> some View {
        if let failure = state?.failure {
            VStack(alignment: .leading, spacing: 8) {
                Text(failure == .pageunavailable ? "Couldn’t load the next page." : "Transaction history is unavailable.")
                    .accessibilityIdentifier("history.failure")
                Button("Try again", action: model.native.retry)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("history.retry")
            }
        } else if state?.isBusy == true || state?.hasLoaded != true {
            ProgressView(state?.hasLoaded == true ? "Loading more transactions…" : "Loading transactions…")
        } else if state?.rows.isEmpty == true {
            VStack(alignment: .leading, spacing: 8) {
                Text(state?.hasFilters == true ? "No transactions match these filters." : "No recorded transactions yet.")
                    .accessibilityIdentifier("history.empty")
                if state?.hasFilters == true {
                    Button("Clear filters") {
                        _ = model.native.apply(draft: HistoryDraft().filters)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("history.clear")
                }
            }
        } else if state?.canLoadMore == true {
            Button("Load more", action: model.native.loadMore)
                .accessibilityIdentifier("history.loadMore")
        }
    }

    private func filterSummary(_ filters: IosHistoryFilters) -> Text {
        let dates = switch (filters.from, filters.through) {
        case let (from?, through?): "\(from) – \(through)"
        case let (from?, nil): "From \(from)"
        case let (nil, through?): "Through \(through)"
        default: "All dates"
        }
        let account: String
        switch filters.account {
        case nil: account = "All accounts, including unassigned"
        case "none": account = "Unassigned"
        case let id?: account = model.label(for: id)
        }
        let category = model.state?.categories.first { $0.id == filters.category }?.name
        let kind = filters.kind.map(historyKind) ?? "All types"
        let categorySummary = filters.category == nil ? "" : " · \(category ?? "Selected category")"
        return Text("\(dates) · \(filters.currency ?? "All currencies")\n\(account) · \(kind)\(categorySummary)")
    }

    private func sections(_ rows: [IosHistoryRow]) -> [HistorySection] {
        var sections: [HistorySection] = []
        for row in rows {
            if sections.last?.date == row.date {
                sections[sections.count - 1].rows.append(row)
            } else {
                sections.append(HistorySection(date: row.date, rows: [row]))
            }
        }
        return sections
    }
}

private struct HistorySection {
    let date: String
    var rows: [IosHistoryRow]
}

private struct TransactionHistoryRow: View {
    @Environment(\.locale) private var locale
    let row: IosHistoryRow
    let account: String
    let destination: String?
    let category: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(row.activityDescription ?? destination.map { "\(account) → \($0)" } ?? historyKind(row.kind))
                .font(.headline)
            if let amount = row.receivedAmount, let currency = row.receivedCurrency {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sent: \(money(row.amount, row.currency))")
                    Text("Received: \(money(amount, currency))")
                }
                .font(CuenoraType.body)
            } else {
                Text(signedAmount).font(CuenoraType.body)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(historyKind(row.kind))
                Text(destination.map { "\(account) → \($0)" } ?? account)
                if let category { Text(category) }
                if row.isVoided { Text("Voided") }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }

    private var signedAmount: String {
        let sign = switch row.kind {
        case "EXPENSE": "−"
        case "INCOME", "INTEREST_INCOME": "+"
        default: ""
        }
        return sign + money(row.amount, row.currency)
    }

    private func money(_ amount: String, _ currency: String) -> String {
        "\(currency) \(amount.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? "."))"
    }
}

private func historyKind(_ kind: String) -> String {
    switch kind {
    case "INCOME": "Income"
    case "EXPENSE": "Expense"
    case "TRANSFER": "Transfer"
    case "OPENING_BALANCE": "Opening balance"
    case "INTEREST_INCOME": "Credited interest"
    default: "Recorded activity"
    }
}

private struct HistoryDraft {
    var from: Date?
    var through: Date?
    var currency: String?
    var account: String?
    var kind: String?
    var category: String?

    init(_ filters: IosHistoryFilters? = nil) {
        from = filters?.from.flatMap(Self.formatter.date(from:))
        through = filters?.through.flatMap(Self.formatter.date(from:))
        currency = filters?.currency
        account = filters?.account
        kind = filters?.kind
        category = filters?.category
    }

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    static var formatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    var filters: IosHistoryFilters {
        let formatter = Self.formatter
        return IosHistoryFilters(
            from: from.map(formatter.string(from:)), through: through.map(formatter.string(from:)),
            currency: currency, account: account, kind: kind, category: category
        )
    }

    var reversed: Bool {
        guard let from, let through else { return false }
        return Self.calendar.compare(from, to: through, toGranularity: .day) == .orderedDescending
    }
}

private struct TransactionFilterSheet: View {
    @ObservedObject var model: TransactionHistoryModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: HistoryDraft
    @State private var rejected = false

    init(model: TransactionHistoryModel, filters: IosHistoryFilters) {
        self.model = model
        _draft = State(initialValue: HistoryDraft(filters))
    }

    var body: some View {
        NativeNavigation {
            Form {
                Section {
                    optionalDate("From date", value: $draft.from)
                    optionalDate("Through date", value: $draft.through)
                } footer: {
                    Text("Dates refer to when the activity happened, not when it was edited.")
                }
                Picker("Currency", selection: $draft.currency) {
                    Text("All currencies").tag(String?.none)
                    ForEach(["SEK", "EUR", "USD"], id: \.self) { Text($0).tag(Optional($0)) }
                }
                Picker("Account", selection: $draft.account) {
                    Text("All accounts").tag(String?.none)
                    Text("Unassigned").tag(Optional("none"))
                    ForEach(model.state?.accounts ?? [], id: \.id) { choice in
                        Text("\(choice.name) · \(choice.currency ?? "")").tag(Optional(choice.id))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("history.account")
                if model.state?.canLoadMoreAccounts == true {
                    Button("Load more accounts", action: model.native.loadMoreAccounts)
                        .disabled(model.state?.choicesBusy == true)
                }
                Picker("Type", selection: $draft.kind) {
                    Text("All types").tag(String?.none)
                    ForEach(["INCOME", "EXPENSE", "TRANSFER", "OPENING_BALANCE", "INTEREST_INCOME"], id: \.self) {
                        Text(historyKind($0)).tag(Optional($0))
                    }
                }
                Picker("Category", selection: $draft.category) {
                    Text("All categories").tag(String?.none)
                    ForEach(model.state?.categories ?? [], id: \.id) { Text($0.name).tag(Optional($0.id)) }
                }
                if model.state?.choicesBusy == true { ProgressView("Loading filter choices…") }
                if model.state?.choicesUnavailable == true {
                    Text("Some filter choices are unavailable.")
                    Button("Retry filter choices", action: model.native.retryChoices)
                }
                if draft.reversed || rejected {
                    Text(draft.reversed ? "Through date must not be before from date." : "Check the filters and try again.")
                        .foregroundStyle(.secondary)
                }
                Button("Reset filters") {
                    draft = HistoryDraft()
                    rejected = false
                }
            }
            .environment(\.calendar, HistoryDraft.calendar)
            .environment(\.timeZone, HistoryDraft.calendar.timeZone)
            .navigationTitle("Filter transactions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("history.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if model.native.apply(draft: draft.filters) { dismiss() } else { rejected = true }
                    }
                    .disabled(draft.reversed)
                    .accessibilityIdentifier("history.apply")
                }
            }
        }
        .onAppear(perform: model.native.loadChoicesIfNeeded)
    }

    @ViewBuilder
    private func optionalDate(_ title: String, value: Binding<Date?>) -> some View {
        Toggle(title, isOn: Binding(
            get: { value.wrappedValue != nil },
            set: { value.wrappedValue = $0 ? Date() : nil }
        ))
        if let date = value.wrappedValue {
            DatePicker(title, selection: Binding(
                get: { value.wrappedValue ?? date },
                set: { value.wrappedValue = $0 }
            ), displayedComponents: .date)
        }
    }
}

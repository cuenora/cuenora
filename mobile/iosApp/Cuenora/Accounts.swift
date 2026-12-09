import CuenoraShared
import SwiftUI

@MainActor
final class AccountsModel: ObservableObject {
    @Published private(set) var presentation: IosAccountsPresentation?
    let native: IosAccounts

    init(_ native: IosAccounts) {
        self.native = native
        native.observe { [weak self] value in self?.presentation = value }
    }

    func clear() { presentation = nil }

    func refresh() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            native.refresh(onFinished: { continuation.resume() })
        }
    }

    func refreshFromButton() { native.refresh(onFinished: {}) }
}

struct AccountsScreen: View {
    @ObservedObject var model: AccountsModel
    let savings: SavingsModel
    let firstAccount: (() -> Void)?
    let record: (RecordingRoute) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        let state = model.presentation
        let rows = state?.rows ?? []
        styledList {
            if let firstAccount, state?.hasLoaded == true, rows.isEmpty {
                Button(action: firstAccount) {
                    Text("Add account")
                        .foregroundStyle(theme.actionText)
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.actionFill)
                .accessibilityIdentifier("accounts.addFirst")
                .listRowBackground(theme.canvas)
                .listRowSeparator(.hidden)
            }

            HStack {
                Text("Recorded balances · grouped by currency")
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
                    .accessibilityIdentifier("destination.accounts")
                Spacer()
                Button(action: model.refreshFromButton) {
                    Label("Refresh accounts", systemImage: "arrow.clockwise")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.accent)
                .disabled(state?.isBusy == true)
                .accessibilityIdentifier("accounts.refresh")
            }
            .listRowBackground(theme.canvas)
            .listRowSeparator(.hidden)

            NavigationLink {
                SavingsOverview(accounts: model, model: savings)
            } label: {
                Label("Savings", systemImage: "banknote")
            }
            .accessibilityIdentifier("savings.overview")
            .listRowBackground(theme.canvas)

            ForEach(currencyOrder(rows), id: \.self) { currency in
                Section {
                    ForEach(rows.filter { $0.currency == currency }, id: \.id) { row in
                        NavigationLink {
                            AccountDetail(model: model, savings: savings, id: row.id, record: record)
                        } label: {
                            AccountListRow(row: row)
                        }
                        .accessibilityLabel(accessibleLabel(row))
                        .accessibilityIdentifier("accounts.row.\(row.id)")
                        .listRowBackground(theme.canvas)
                    }
                } header: {
                    Text(verbatim: currency)
                        .font(CuenoraType.body)
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityIdentifier("accounts.currency.\(currency)")
                }
            }

            status(state, theme: theme)

            if !rows.isEmpty {
                Text("Balances come from recorded account movements.")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
                    .listRowBackground(theme.canvas)
                    .listRowSeparator(.hidden)
            }
        }
        .navigationTitle("Accounts")
        .navigationBarTitleDisplayMode(.large)
        .background(theme.canvas.ignoresSafeArea())
        .refreshable { await model.refresh() }
        .onAppear(perform: model.native.loadIfNeeded)
    }

    @ViewBuilder
    private func styledList<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let list = List(content: content).listStyle(.plain)
        if #available(iOS 16, *) {
            list.scrollContentBackground(.hidden)
        } else {
            list
        }
    }

    @ViewBuilder
    private func status(_ state: IosAccountsPresentation?, theme: CuenoraTheme) -> some View {
        if let failure = state?.failure {
            VStack(alignment: .leading, spacing: 12) {
                Text(failureText(failure))
                    .foregroundStyle(theme.secondaryText)
                    .accessibilityIdentifier("accounts.failure")
                Button("Try again", action: model.native.retry)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("accounts.retry")
            }
            .listRowBackground(theme.canvas)
        } else if state?.isBusy == true || state?.hasLoaded != true {
            ProgressView(state?.hasLoaded == true ? "Loading more accounts…" : "Loading accounts…")
                .listRowBackground(theme.canvas)
        } else if state?.rows.isEmpty == true {
            Text("No accounts yet")
                .foregroundStyle(theme.secondaryText)
                .accessibilityIdentifier("accounts.empty")
                .listRowBackground(theme.canvas)
        } else if state?.canLoadMore == true {
            Button("Load more", action: model.native.loadMore)
                .accessibilityIdentifier("accounts.loadMore")
                .listRowBackground(theme.canvas)
        }
    }

    private func currencyOrder(_ rows: [IosAccountRow]) -> [String] {
        let visibleCurrencies = Set(rows.map(\.currency))
        return ["SEK", "EUR", "USD"].filter { visibleCurrencies.contains($0) }
    }

    private func accessibleLabel(_ row: IosAccountRow) -> Text {
        Text("\(row.name), \(row.typeLabel), \(row.statusLabel), \(row.localizedBalance(locale))")
    }

    private func failureText(_ failure: IosAccountsFailure) -> LocalizedStringKey {
        switch failure {
        case .accessdenied: "You don’t have access to these accounts."
        case .pageunavailable: "Couldn’t load more accounts."
        default: "Couldn’t load your accounts."
        }
    }
}

private struct AccountListRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    let row: IosAccountRow

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: row.name)
                .font(.headline)
                .foregroundStyle(theme.text)
            Text("\(row.typeLabel) · \(row.statusLabel)")
                .font(.footnote)
                .foregroundStyle(theme.secondaryText)
            Text(verbatim: row.localizedBalance(locale))
                .font(CuenoraType.accountBalance)
                .foregroundStyle(theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}

private struct AccountDetail: View {
    @ObservedObject var model: AccountsModel
    let savings: SavingsModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    let id: String
    let record: (RecordingRoute) -> Void

    var body: some View {
        let theme = CuenoraTheme(colorScheme)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let row = model.presentation?.rows.first(where: { $0.id == id }) {
                    Text(verbatim: row.name)
                        .font(CuenoraType.heading)
                        .foregroundStyle(theme.text)
                        .accessibilityAddTraits(.isHeader)

                    Text("\(row.typeLabel) · \(row.currency) · \(row.statusLabel)")
                        .foregroundStyle(theme.secondaryText)
                        .accessibilityIdentifier("accounts.detailMetadata")

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recorded balance")
                            .font(.headline)
                            .foregroundStyle(theme.text)
                            .accessibilityAddTraits(.isHeader)
                        Text(verbatim: row.localizedBalance(locale))
                            .font(CuenoraType.recordedBalance)
                            .foregroundStyle(theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("accounts.detailBalance")
                    }
                    if row.isSavings {
                        NavigationLink {
                            SavingsDetail(accounts: model, model: savings, row: row)
                        } label: {
                            Label("Savings and interest", systemImage: "banknote")
                        }
                        .accessibilityIdentifier("savings.accountDetail")
                    }
                    if !row.isArchived { RecordingActions(account: row, open: record) }
                } else if model.presentation?.isBusy == true {
                    ProgressView("Loading account…")
                } else {
                    CuenoraNotice(title: "Account unavailable", message: "Return to Accounts to try again.")
                }
            }
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("Account details")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension IosAccountRow {
    var typeLabel: String { isSavings ? String(localized: "Savings account") : String(localized: "Normal account") }
    var statusLabel: String { isArchived ? String(localized: "Archived") : String(localized: "Active") }

    func localizedBalance(_ locale: Locale) -> String {
        // The shared money serializer already produced an exact signed decimal string.
        "\(currency) \(balance.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? "."))"
    }
}

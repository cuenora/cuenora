import CuenoraShared
import SwiftUI

@MainActor
final class DashboardModel: ObservableObject {
    @Published private(set) var planning: PlanningScreenState?
    @Published private(set) var insights: InsightsState?
    let native: IosDashboard

    init(_ native: IosDashboard) {
        self.native = native
        native.observePlanning { [weak self] value in self?.planning = value }
        native.observeInsights { [weak self] value in self?.insights = value }
    }

    func clear() {
        planning = nil
        insights = nil
    }
}

struct HomeDashboard: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.locale) private var locale
    @State private var cutoff: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let report = model.planning?.planning {
                postedBalances(report)
                Divider()
                paymentPlanning(report)
                Text("Snapshot: \(report.asOf)").font(.caption).foregroundStyle(.secondary)
                Button("Refresh dashboard", action: model.native.refreshPlanning)
            } else if model.planning?.failure != nil {
                CuenoraNotice(title: "Dashboard unavailable", message: "Posted balances and payment planning could not be loaded.")
                Button("Try again", action: model.native.refreshPlanning)
                    .accessibilityIdentifier("dashboard.retry")
            } else {
                ProgressView("Loading dashboard…")
            }
        }
        .onAppear(perform: model.native.openPlanning)
        .buttonStyle(.bordered)
    }

    private func postedBalances(_ report: AccountPlanning) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            dashboardHeading("Posted balances")
            if report.accounts.isEmpty { Text("No accounts yet.") }
            ForEach(dashboardCurrencies, id: \.name) { currency in
                let accounts = report.accounts.filter { $0.currency == currency }
                if !accounts.isEmpty {
                    metric("Total posted", currency, model.native.sumPosted(values: accounts.map(\.currentBalance)), locale)
                    let savings = accounts.filter { $0.type == .savings }
                    if !savings.isEmpty {
                        metric("Savings (included)", currency, model.native.sumPosted(values: savings.map(\.currentBalance)), locale)
                    }
                }
            }
        }
    }

    private func paymentPlanning(_ report: AccountPlanning) -> some View {
        let through = model.native.dateText(date: report.through)
        return VStack(alignment: .leading, spacing: 12) {
            dashboardHeading("Payment planning")
            Text("Through \(through), including overdue pending payments.")
            Button("Change planning date") { cutoff = CivilDate.parse(through) }
            if let cutoff {
                DatePicker("Plan through", selection: Binding(
                    get: { self.cutoff ?? cutoff },
                    set: { self.cutoff = $0 }
                ), displayedComponents: .date)
                .environment(\.calendar, CivilDate.calendar)
                .environment(\.timeZone, CivilDate.calendar.timeZone)
                Button("Apply planning date") {
                    model.native.planThrough(date: CivilDate.format(cutoff))
                    self.cutoff = nil
                }
                Button("Cancel") { self.cutoff = nil }
            }
            if model.planning?.selectedThrough != nil {
                Button("Use default planning date") { model.native.planThrough(date: nil) }
            }
            Text("Funding difference = posted balance minus pending and projected payments. It is not available-to-spend money.")
                .font(.footnote).foregroundStyle(.secondary)
            if !report.complete {
                CuenoraNotice(title: "Planning is incomplete", message: "Incomplete coverage is not treated as zero.")
            }
            ForEach(dashboardCurrencies, id: \.name) { currency in
                let accounts = report.accounts.filter { $0.currency == currency }
                if !accounts.isEmpty {
                    Text(currency.name).font(.headline).accessibilityAddTraits(.isHeader)
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(accounts, id: \.id) { account in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(account.name).font(.headline)
                                if account.status == .archived { Text("Archived").font(.caption) }
                                metric("Posted balance", currency, account.currentBalance, locale)
                                commitmentAmounts(currency, pending: account.pendingTotal, projected: account.projectedTotal, complete: account.complete)
                                if let difference = account.planningDifference {
                                    metric("Funding difference (estimate)", currency, difference, locale)
                                } else {
                                    Text("Funding difference unavailable").foregroundStyle(.secondary)
                                }
                            }
                            Divider()
                        }
                    }
                }
            }
            let unassigned = report.unassigned.filter { !$0.complete || $0.pendingTotal != "0.00" || $0.projectedTotal != "0.00" }
            if !unassigned.isEmpty {
                dashboardHeading("Unassigned payments")
                Text("These do not reduce any account’s funding difference.").font(.footnote)
                ForEach(unassigned, id: \.currency) { row in
                    commitmentAmounts(row.currency, pending: row.pendingTotal, projected: row.projectedTotal, complete: row.complete)
                }
            }
        }
    }

    @ViewBuilder
    private func commitmentAmounts(
        _ currency: CuenoraShared.Currency, pending: String, projected: String, complete: Bool
    ) -> some View {
        metric(complete ? "Pending payments" : "Known pending payments (incomplete)", currency, pending, locale)
        metric(complete ? "Projected payments" : "Known projected payments (incomplete)", currency, projected, locale)
    }
}

struct InsightsDashboard: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.locale) private var locale
    @State private var dateDraft: DateDraft?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                dashboardHeading("Insights").accessibilityIdentifier("destination.insights")
                Text("Realized money only. Net flow is not an account balance.").foregroundStyle(.secondary)
                if let range = model.insights?.range {
                    Text("Period: \(range.dateFrom) through \(range.dateTo), inclusive")
                    dateControls(range)
                }
                if model.insights?.error != nil {
                    CuenoraNotice(title: "Insights unavailable", message: "The complete set of reports could not be loaded.")
                    Button("Try again", action: model.native.refreshInsights)
                } else if let state = model.insights, let report = state.report,
                          let current = report.currencies.first(where: { $0.currency == state.selectedCurrency }) {
                    Picker("Currency", selection: Binding(get: { state.selectedCurrency }, set: model.native.pickCurrency)) {
                        ForEach(report.currencies, id: \.currency) { Text($0.currency.name).tag($0.currency) }
                    }
                    .pickerStyle(.segmented)
                    statistics(current)
                    Button("Refresh insights", action: model.native.refreshInsights)
                } else {
                    ProgressView("Loading insights…")
                }
            }
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .onAppear(perform: model.native.openInsights)
    }

    @ViewBuilder
    private func dateControls(_ range: InsightsDateRange) -> some View {
        if let draft = Binding($dateDraft) {
            VStack(alignment: .leading) {
                DatePicker("From", selection: draft.from, displayedComponents: .date)
                DatePicker("Through", selection: draft.to, displayedComponents: .date)
                if let error = model.insights?.dateError {
                    Text(error).foregroundStyle(.secondary)
                }
                Button("Apply reporting dates") {
                    let dates = draft.wrappedValue
                    model.native.applyInsights(from: CivilDate.format(dates.from), to: CivilDate.format(dates.to))
                }
                Button("Cancel") { dateDraft = nil }
            }
            .environment(\.calendar, CivilDate.calendar)
            .environment(\.timeZone, CivilDate.calendar.timeZone)
            .disabled(model.insights?.busy == true)
            .onChange(of: model.insights?.busy) { busy in
                if busy == true { dateDraft = nil }
            }
        } else {
            Button("Change reporting dates") {
                if let from = CivilDate.parse(range.dateFrom), let to = CivilDate.parse(range.dateTo) {
                    dateDraft = DateDraft(from: from, to: to)
                }
            }
            Button("Use current month", action: model.native.resetInsights)
                .disabled(model.insights?.busy == true)
        }
    }

    private func statistics(_ report: InsightsCurrencyReport) -> some View {
        let currency = report.currency
        return VStack(alignment: .leading, spacing: 12) {
            dashboardHeading("Period totals")
            metric("Realized income", currency, report.income, locale)
            metric("Realized spending", currency, report.expenses, locale)
            metric("Net flow", currency, report.netFlow, locale)
            DisclosureGroup("Monthly flows") {
                ForEach(report.months, id: \.month) { month in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(month.month).font(.headline)
                        metric("Realized income", currency, month.income, locale)
                        metric("Realized spending", currency, month.expenses, locale)
                        metric("Net flow", currency, month.netFlow, locale)
                    }
                    .padding(.vertical, 4)
                }
            }
            DisclosureGroup("Spending by category") {
                metric("Reported category total", currency, report.distributionExpenses, locale)
                if report.distributionExpenses == "0.00" { Text("No realized spending for this currency.") }
                ForEach(report.categories, id: \.id) { category in
                    metric(category.name ?? "Uncategorized", currency, category.expenses, locale)
                    if let percentage = category.percentage {
                        Text(verbatim: "\(localAmount(percentage, locale))%")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Text("Totals, monthly flows, and categories are separate reports and may reflect different update times.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}

private struct DateDraft {
    var from: Date
    var to: Date
}

private enum CivilDate {
    // UTC just represents date-only picker fields. The server and shared reader choose defaults in the profile zone.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private static var formatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    static func parse(_ date: String) -> Date? { formatter.date(from: date) }
    static func format(_ date: Date) -> String { formatter.string(from: date) }
}

private let dashboardCurrencies: [CuenoraShared.Currency] = [.sek, .eur, .usd]

private func dashboardHeading(_ text: LocalizedStringKey) -> some View {
    Text(text).font(.title2).accessibilityAddTraits(.isHeader)
}

private func metric(_ label: String, _ currency: CuenoraShared.Currency, _ amount: String, _ locale: Locale) -> some View {
    Text(verbatim: "\(label): \(currency.name) \(localAmount(amount, locale))")
}

private func localAmount(_ amount: String, _ locale: Locale) -> String {
    amount.replacingOccurrences(of: ".", with: locale.decimalSeparator ?? ".")
}

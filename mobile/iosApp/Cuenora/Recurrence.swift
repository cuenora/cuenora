import CuenoraShared
import SwiftUI

@MainActor
final class RecurrenceModel: ObservableObject {
    @Published private(set) var state: RecurrenceScreenState?
    @Published var editor: RecurrenceEditRoute?
    let native: IosRecurrence

    init(_ native: IosRecurrence) {
        self.native = native
        native.observe { [weak self] value in
            self?.state = value
            if value.notice == .accessdenied { self?.editor = nil }
        }
    }

    func clear() {
        editor = nil
        state = nil
    }

    var canChangePlans: Bool {
        guard let state else { return false }
        return state.profile?.emailVerified == true && state.notice == nil &&
            !state.busy && !state.pendingRetry && !state.requiresRefresh
    }

    func categoryName(_ id: CategoryId?) -> String {
        guard let id else { return String(localized: "Uncategorized") }
        return state?.categories.first { $0.id == id }?.name ?? String(localized: "Category unavailable")
    }

    var rules: [RecurrenceRule] {
        state?.notice == .accessdenied ? [] : state?.rules ?? []
    }

    var occurrences: [RecurrenceOccurrence] {
        state?.notice == .accessdenied ? [] : state?.occurrences ?? []
    }

    func accountName(_ id: AccountId?) -> String {
        guard let id else { return String(localized: "Unassigned") }
        return state?.accounts.first { $0.account.id == id }?.account.name.value
            ?? String(localized: "Account unavailable")
    }
}

struct RecurrenceScreen: View {
    @ObservedObject var model: RecurrenceModel

    var body: some View {
        List {
            RecurrenceReadStatus(model: model)
            if model.state?.notice != .accessdenied {
                Section {
                    NavigationLink {
                        RecurrenceRules(model: model)
                    } label: {
                        Label("Manage recurring rules", systemImage: "calendar.badge.clock")
                    }
                    .accessibilityIdentifier("recurrence.rules")
                }
                Section("Planned · not recorded") {
                    ForEach(model.occurrences, id: \.id) { item in
                        NavigationLink {
                            RecurrenceOccurrenceDetail(model: model, id: item.id)
                        } label: {
                            RecurrenceRow(
                                title: item.description_ ?? String(localized: "Planned payment"),
                                amount: amount(item.amount),
                                subtitle: occurrenceSubtitle(item)
                            )
                        }
                        .accessibilityIdentifier("recurrence.occurrence.\(model.native.occurrenceIdentity(value: item.id))")
                    }
                    if model.state?.hasMoreOccurrences == true {
                        Button("Load more payments", action: model.native.loadMoreOccurrences)
                            .disabled(model.state?.busy == true)
                    }
                    if model.occurrences.isEmpty, model.state?.busy == false, model.state?.notice == nil {
                        Text("No upcoming payments.").foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Upcoming payments")
        .task { model.native.loadIfNeeded() }
        .sheet(item: $model.editor, onDismiss: model.native.cancelReview) { route in
            RecurrenceEditor(model: model, route: route)
        }
    }

    private func occurrenceSubtitle(_ item: RecurrenceOccurrence) -> String {
        let detail = "\(model.native.dateText(value: item.dueOn)) · \(model.accountName(item.accountId))"
        return model.native.isOverdue(value: item.dueOn) ? String(localized: "Overdue · \(detail)") : detail
    }

    private func amount(_ value: Money) -> String { recurrenceAmount(value, model: model) }
}

private struct RecurrenceRules: View {
    @ObservedObject var model: RecurrenceModel

    var body: some View {
        List {
            RecurrenceReadStatus(model: model)
            if model.state?.notice != .accessdenied {
                Button("Add recurring expense") { model.editor = .create }
                    .disabled(!model.canChangePlans)
                    .accessibilityIdentifier("recurrence.create")
            }
            ForEach(model.rules, id: \.id) { rule in
                NavigationLink {
                    RecurrenceRuleDetail(model: model, id: rule.id)
                } label: {
                    RecurrenceRow(
                        title: rule.description_ ?? String(localized: "Recurring expense"),
                        amount: recurrenceAmount(rule.amount, model: model),
                        subtitle: "\(rule.cadence.capitalized) · \(rule.state == .paused ? "Paused" : "Active")"
                    )
                }
                .accessibilityIdentifier("recurrence.rule.\(model.native.ruleIdentity(value: rule.id))")
            }
            if model.state?.notice != .accessdenied, model.state?.hasMoreRules == true {
                Button("Load more rules", action: model.native.loadMoreRules)
                    .disabled(model.state?.busy == true)
            }
            if model.rules.isEmpty, model.state?.busy == false, model.state?.notice == nil {
                Text("No recurring rules.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Recurring rules")
    }
}

private struct RecurrenceOccurrenceDetail: View {
    @ObservedObject var model: RecurrenceModel
    let id: OccurrenceId

    var body: some View {
        List {
            RecurrenceReadStatus(model: model)
            if let item = model.occurrences.first(where: { $0.id == id }) {
                Section(item.description_ ?? "Planned payment") {
                    Text("This payment is planned. It hasn’t been recorded as spending.")
                        .accessibilityIdentifier("recurrence.plannedNotice")
                    LabeledContentCompat(label: "Planned amount", value: recurrenceAmount(item.amount, model: model))
                    LabeledContentCompat(label: "Due date", value: model.native.dateText(value: item.dueOn))
                    LabeledContentCompat(label: "Scheduled date", value: model.native.dateText(value: item.scheduledOn))
                    LabeledContentCompat(label: "Planned account", value: model.accountName(item.accountId))
                    LabeledContentCompat(label: "Category", value: model.categoryName(item.categoryId))
                }
                Section("Payment actions") {
                    Button("Record actual payment") { model.editor = .actual(item) }
                        .accessibilityIdentifier("recurrence.confirm")
                    Button("Postpone payment") { model.editor = .postpone(item) }
                        .accessibilityIdentifier("recurrence.postpone")
                    Button("Skip this payment") { model.editor = .skip(item) }
                        .accessibilityIdentifier("recurrence.skip")
                }
                .disabled(!model.canChangePlans)
                if model.rules.contains(where: { $0.id == item.ruleId }) {
                    NavigationLink("View recurring rule") {
                        RecurrenceRuleDetail(model: model, id: item.ruleId)
                    }
                }
            } else if model.state?.busy == false, model.state?.notice == nil {
                Text("This payment is no longer in the list.")
            }
        }
        .navigationTitle("Planned payment")
    }
}

private struct RecurrenceRuleDetail: View {
    @ObservedObject var model: RecurrenceModel
    let id: RuleId

    var body: some View {
        List {
            RecurrenceReadStatus(model: model)
            if let rule = model.rules.first(where: { $0.id == id }) {
                Section(rule.description_ ?? "Recurring expense") {
                    LabeledContentCompat(label: "Planned amount", value: recurrenceAmount(rule.amount, model: model))
                    LabeledContentCompat(label: "Frequency", value: rule.cadence.capitalized)
                    LabeledContentCompat(label: "Starts on", value: model.native.dateText(value: rule.startsOn))
                    if let end = rule.endsOn {
                        LabeledContentCompat(label: "Ends on", value: model.native.dateText(value: end))
                    }
                    LabeledContentCompat(label: "Time zone", value: rule.timeZone)
                    LabeledContentCompat(label: "Planned account", value: model.accountName(rule.accountId))
                    LabeledContentCompat(label: "Category", value: model.categoryName(rule.categoryId))
                }
                Section("Rule actions") {
                    Button("Edit rule") { model.editor = .edit(rule) }
                        .accessibilityIdentifier("recurrence.edit")
                    if rule.state == .paused {
                        Button("Resume rule") { model.editor = .resume(rule) }
                            .accessibilityIdentifier("recurrence.resume")
                    } else {
                        Button("Pause rule") { model.editor = .pause(rule) }
                            .accessibilityIdentifier("recurrence.pause")
                    }
                }
                .disabled(!model.canChangePlans)
            }
        }
        .navigationTitle("Recurring rule")
    }
}

private struct RecurrenceReadStatus: View {
    @ObservedObject var model: RecurrenceModel

    var body: some View {
        if model.state?.notice == .accessdenied {
            CuenoraNotice(title: "Upcoming payments unavailable", message: "Verify your access and sign in again.")
        } else if model.state == nil || model.state?.busy == true {
            ProgressView("Loading upcoming payments…")
        } else if model.state?.pendingRetry == true {
            CuenoraNotice(title: "Request not confirmed", message: "Review the original request before retrying. It won’t be sent automatically.")
            if model.state?.pendingReview != nil {
                Button("Review original request") { model.editor = .recover }
                    .accessibilityIdentifier("recurrence.recover")
            } else {
                Button("Check saved request", action: model.native.refresh)
            }
        } else if model.state?.requiresRefresh == true {
            CuenoraNotice(title: "Request not confirmed", message: "Refresh to see what changed before trying again.")
            Button("Refresh plans", action: model.native.refresh)
        } else if model.state?.notice == .storageunavailable {
            CuenoraNotice(title: "Secure storage unavailable", message: "Unlock this device and try again.")
            Button("Try again", action: model.native.retryRead)
        } else if model.state?.notice == .serviceunavailable || model.state?.notice == .networkunavailable {
            CuenoraNotice(title: "Couldn’t load upcoming payments", message: "Try again to retrieve the latest plans.")
            Button("Try again") {
                if model.state?.writeSucceeded == true { model.native.refresh() }
                else { model.native.retryRead() }
            }
        } else if model.state?.profile != nil {
            Button("Refresh plans", action: model.native.refresh)
        }
    }
}

private struct RecurrenceRow: View {
    let title: String
    let amount: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title).font(.headline)
            Text(verbatim: amount).monospacedDigit()
            Text(verbatim: subtitle).font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

private func recurrenceAmount(_ value: Money, model: RecurrenceModel) -> String {
    "\(value.currency.name) \(model.native.amountText(value: value).replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? "."))"
}

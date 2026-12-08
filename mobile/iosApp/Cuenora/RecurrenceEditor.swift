import CuenoraShared
import SwiftUI

enum RecurrenceEditRoute: Identifiable {
    case create, edit(RecurrenceRule), pause(RecurrenceRule), resume(RecurrenceRule)
    case actual(RecurrenceOccurrence), postpone(RecurrenceOccurrence), skip(RecurrenceOccurrence)
    case recover

    var id: String {
        switch self {
        case .create: "create"
        case .edit: "edit"
        case .pause: "pause"
        case .resume: "resume"
        case .actual: "actual"
        case .postpone: "postpone"
        case .skip: "skip"
        case .recover: "recover"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .create: "Add recurring expense"
        case .edit: "Edit recurring rule"
        case .pause: "Pause recurring rule"
        case .resume: "Resume recurring rule"
        case .actual: "Record actual payment"
        case .postpone: "Postpone payment"
        case .skip: "Skip payment"
        case .recover: "Original request"
        }
    }
}

private struct RecurrenceDraft {
    var amount = ""
    var currency = Currency.sek
    var date = ""
    var end = ""
    var cadence = "monthly"
    var zone = ""
    var account: AccountId?
    var category: CategoryId?
    var memo = ""

    init(route: RecurrenceEditRoute, native: IosRecurrence) {
        switch route {
        case .edit(let rule):
            amount = native.amountText(value: rule.amount)
            currency = rule.amount.currency
            date = native.dateText(value: rule.startsOn)
            end = rule.endsOn.map { native.dateText(value: $0) } ?? ""
            cadence = rule.cadence
            zone = rule.timeZone
            account = rule.accountId
            category = rule.categoryId
            memo = rule.description_ ?? ""
        case .actual(let occurrence):
            amount = native.amountText(value: occurrence.amount)
            currency = occurrence.amount.currency
            account = occurrence.accountId
            category = occurrence.categoryId
            memo = occurrence.description_ ?? ""
        default: break
        }
    }

    var normalizedAmount: String {
        amount.replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: ".")
    }

    var descriptionOrNil: String? { memo.isEmpty ? nil : memo }

    var rule: RecurrenceRuleDraft {
        RecurrenceRuleDraft(
            amount: normalizedAmount, currency: currency, cadence: cadence,
            startsOn: date, endsOn: end.isEmpty ? nil : end, timeZone: zone,
            accountId: account, categoryId: category, description: descriptionOrNil
        )
    }

    var payment: ActualPaymentDraft {
        ActualPaymentDraft(
            amount: normalizedAmount, currency: currency, occurredOn: date,
            accountId: account, categoryId: category, description: descriptionOrNil
        )
    }
}

struct RecurrenceEditor: View {
    @ObservedObject var model: RecurrenceModel
    let route: RecurrenceEditRoute
    @Environment(\.dismiss) private var dismiss
    @State private var draft: RecurrenceDraft
    @State private var showZones = false
    @State private var sent = false
    private enum Field { case amount, date, end, memo }
    @FocusState private var focus: Field?

    init(model: RecurrenceModel, route: RecurrenceEditRoute) {
        self.model = model
        self.route = route
        _draft = State(initialValue: RecurrenceDraft(route: route, native: model.native))
    }

    var body: some View {
        NativeNavigation {
            Form {
                if let state = model.state, state.notice != .accessdenied {
                    content(state)
                } else {
                    Text("This request is no longer available.")
                }
            }
            .navigationTitle(route.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .disabled(model.state?.busy == true)
                        .accessibilityIdentifier("recurrence.close")
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                        .accessibilityIdentifier("recurrence.dismissKeyboard")
                }
            }
            .onAppear(perform: prepareSimpleReview)
            .sheet(isPresented: $showZones) {
                ZoneSelection(title: "Rule time zone") { zone in
                    draft.zone = zone
                    showZones = false
                }
            }
        }
        .interactiveDismissDisabled(model.state?.busy == true)
    }

    @ViewBuilder
    private func content(_ state: RecurrenceScreenState) -> some View {
        if state.busy {
            ProgressView(sent ? "Checking request…" : "Reviewing details…")
        } else if sent && state.writeSucceeded {
            Text("Request confirmed.")
                .accessibilityAddTraits(.isHeader)
            Button("Done") { dismiss() }
                .accessibilityIdentifier("recurrence.done")
        } else if state.pendingRetry {
            CuenoraNotice(title: "Request not confirmed", message: "Retry only the original request. Opening this screen does not send anything.")
            if state.notice == .storageunavailable {
                Text("Unlock this device to use secure storage.")
            }
            if let pending = state.pendingReview {
                summary(pending)
                Button("Retry original request") {
                    sent = true
                    model.native.retryPending()
                }
                .accessibilityIdentifier("recurrence.retryWrite")
            } else {
                Text("The saved request could not be read.")
            }
        } else if state.requiresRefresh {
            CuenoraNotice(title: "Request not confirmed", message: "Close this view and refresh your plans before trying again.")
        } else if let review = state.review {
            if let notice = state.notice {
                CuenoraNotice(title: "Can’t continue", message: issueMessage(notice, state: state))
            }
            summary(review)
            Button(review is RecurrenceReviewConfirm ? "Record payment" : "Apply change") {
                sent = true
                model.native.submitReviewed()
            }
            .accessibilityIdentifier("recurrence.submit")
            if hasForm {
                Button("Back to editing") { model.native.cancelReview() }
            }
        } else {
            if let notice = state.notice {
                CuenoraNotice(title: "Can’t continue", message: issueMessage(notice, state: state))
            }
            if hasForm {
                fields(state)
                Button("Review") {
                    focus = nil
                    prepareDraft()
                }
                .accessibilityIdentifier("recurrence.review")
            }
        }
    }

    private var hasForm: Bool {
        switch route {
        case .create, .edit, .actual, .postpone: true
        default: false
        }
    }

    @ViewBuilder
    private func fields(_ state: RecurrenceScreenState) -> some View {
        switch route {
        case .postpone(let item):
            Section("New due date") {
                LabeledContentCompat(label: "Current due date", value: model.native.dateText(value: item.dueOn))
                dateField("YYYY-MM-DD", value: $draft.date)
            }
        case .create, .edit, .actual:
            Section {
                if case .actual(let item) = route {
                    Text("Enter what you actually paid. The planned amount was \(item.amount.currency.name) \(model.native.amountText(value: item.amount)).")
                }
                TextField("Amount", text: $draft.amount)
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .amount)
                    .accessibilityIdentifier("recurrence.amount")
                Picker("Currency", selection: $draft.currency) {
                    ForEach([Currency.sek, .eur, .usd], id: \.self) { currency in
                        Text(verbatim: currency.name).tag(currency)
                    }
                }
                .onChange(of: draft.currency) { _ in draft.account = nil }
                accountChoices(state)
                categoryChoices(state)
                TextField("Description (optional)", text: $draft.memo)
                    .focused($focus, equals: .memo)
            }
            if case .actual = route {
                Section("Actual payment date") { dateField("YYYY-MM-DD", value: $draft.date) }
            } else {
                Section("Schedule") {
                    Picker("Frequency", selection: $draft.cadence) {
                        Text("Weekly").tag("weekly")
                        Text("Monthly").tag("monthly")
                        Text("Quarterly").tag("quarterly")
                        Text("Annual").tag("annual")
                    }
                    dateField("Starts on (YYYY-MM-DD)", value: $draft.date)
                    TextField("Ends on (optional, YYYY-MM-DD)", text: $draft.end)
                        .focused($focus, equals: .end)
                    Button(draft.zone.isEmpty ? String(localized: "Choose time zone") : draft.zone) {
                        focus = nil
                        showZones = true
                    }
                    .accessibilityIdentifier("recurrence.zone")
                }
            }
        default: EmptyView()
        }
    }

    private func dateField(_ title: LocalizedStringKey, value: Binding<String>) -> some View {
        TextField(title, text: value)
            .keyboardType(.numbersAndPunctuation)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focus, equals: .date)
            .accessibilityIdentifier("recurrence.date")
    }

    private func accountChoices(_ state: RecurrenceScreenState) -> some View {
        let eligible = state.accounts.map(\.account).filter {
            $0.currency == draft.currency && ($0.status == .active || $0.id == originalAccount)
        }
        return Picker("Account", selection: $draft.account) {
            Text("Unassigned").tag(nil as AccountId?)
            ForEach(eligible, id: \.id) { account in
                Text(verbatim: account.status == .archived
                     ? String(localized: "\(account.name.value) (archived)")
                     : account.name.value)
                    .tag(Optional(account.id))
                    .disabled(account.status == .archived)
            }
        }
    }

    private var originalAccount: AccountId? {
        switch route {
        case .edit(let rule): rule.accountId
        case .actual(let item): item.accountId
        default: nil
        }
    }

    private func categoryChoices(_ state: RecurrenceScreenState) -> some View {
        Picker("Category", selection: $draft.category) {
            Text("Uncategorized").tag(nil as CategoryId?)
            ForEach(state.categories.filter { $0.kind == .expense }, id: \.id) { category in
                Text(verbatim: category.name).tag(Optional(category.id))
            }
        }
    }

    private func prepareSimpleReview() {
        switch route {
        case .pause(let rule): model.native.preparePause(id: rule.id)
        case .resume(let rule): model.native.prepareResume(id: rule.id)
        case .skip(let item): model.native.prepareSkip(id: item.id)
        default: break
        }
    }

    private func prepareDraft() {
        switch route {
        case .create: model.native.prepareCreate(draft: draft.rule)
        case .edit(let rule): model.native.prepareEdit(id: rule.id, draft: draft.rule)
        case .actual(let item): model.native.prepareConfirm(id: item.id, actual: draft.payment)
        case .postpone(let item): model.native.preparePostpone(id: item.id, dueOn: draft.date)
        default: break
        }
    }

    @ViewBuilder
    private func summary(_ review: any RecurrenceReview) -> some View {
        Section("Review before confirming") {
            if let actual = review as? RecurrenceReviewConfirm {
                occurrenceContext(actual.id)
                let payment = actual.actual
                LabeledContentCompat(label: "Actual payment date", value: payment.occurredOn)
                terms(payment.amount, currency: payment.currency, account: payment.accountId,
                      category: payment.categoryId, memo: payment.description_)
                Text(payment.accountId == nil
                     ? "This records one expense without changing an account balance."
                     : "This records one expense and adjusts the selected account balance.")
                Text("Cuenora doesn’t send money.")
            } else if let create = review as? RecurrenceReviewCreateRule {
                ruleTerms(create.terms)
                Text("This sets up a plan. It does not record spending.")
            } else if let edit = review as? RecurrenceReviewEditRule {
                ruleTerms(edit.terms)
                Text("Changes apply to future generation. Existing occurrences keep their saved details.")
            } else if let pause = review as? RecurrenceReviewPauseRule {
                ruleContext(pause.id)
                Text("Pause future generation. Existing planned payments stay in the list.")
            } else if let resume = review as? RecurrenceReviewResumeRule {
                ruleContext(resume.id)
                Text("Resume future generation. Missed payments from the pause aren’t generated.")
            } else if let postpone = review as? RecurrenceReviewPostpone {
                occurrenceContext(postpone.id)
                LabeledContentCompat(label: "New due date", value: postpone.dueOn)
                Text("This changes the due date only. No expense is recorded.")
            } else if let skip = review as? RecurrenceReviewSkip {
                occurrenceContext(skip.id)
                Text("Skip this payment only. No expense is recorded.")
            }
        }
    }

    private func ruleContext(_ id: RuleId) -> some View {
        LabeledContentCompat(label: "Recurring rule",
                             value: model.rules.first { $0.id == id }?.description_ ??
                                 model.native.ruleIdentity(value: id))
    }

    private func occurrenceContext(_ id: OccurrenceId) -> some View {
        let item = model.occurrences.first { $0.id == id }
        return LabeledContentCompat(
            label: "Planned payment",
            value: item.map {
                "\($0.description_ ?? String(localized: "Planned payment")) · \(model.native.dateText(value: $0.scheduledOn))"
            } ?? model.native.occurrenceIdentity(value: id)
        )
    }

    @ViewBuilder
    private func ruleTerms(_ rule: RecurrenceRuleDraft) -> some View {
        terms(rule.amount, currency: rule.currency, account: rule.accountId,
              category: rule.categoryId, memo: rule.description_)
        LabeledContentCompat(label: "Frequency", value: rule.cadence.capitalized)
        LabeledContentCompat(label: "Starts on", value: rule.startsOn)
        if let end = rule.endsOn { LabeledContentCompat(label: "Ends on", value: end) }
        LabeledContentCompat(label: "Time zone", value: rule.timeZone)
    }

    @ViewBuilder
    private func terms(_ amount: String, currency: Currency, account: AccountId?, category: CategoryId?, memo: String?) -> some View {
        let display = amount.replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".")
        LabeledContentCompat(label: "Amount", value: "\(currency.name) \(display)")
        LabeledContentCompat(label: "Account", value: model.accountName(account))
        LabeledContentCompat(label: "Category", value: model.categoryName(category))
        if let memo { LabeledContentCompat(label: "Description", value: memo) }
    }

    private func issueMessage(_ notice: RecurrenceNotice, state: RecurrenceScreenState) -> LocalizedStringKey {
        switch notice {
        case .zonerequired: "Confirm your profile time zone before recording a payment."
        case .storageunavailable: "Unlock this device to use secure storage, then try again."
        case .requestrejected: "The service didn’t accept these details. Check the form before trying again."
        case .invalidform:
            if route.id == "postpone" { "Enter a valid date after the current due date." }
            else if state.issues.contains(where: { $0.field == "occurredOn" }) { "Enter a valid actual payment date that is not in the future." }
            else if state.issues.contains(where: { $0.field == "amount" }) { "Enter a positive amount with at most two decimal places." }
            else if state.issues.contains(where: { $0.field == "accountId" }) { "Choose an eligible account or leave the payment unassigned." }
            else { "Check the amount, accounts, dates, and time zone before reviewing." }
        default: "Try again later."
        }
    }
}

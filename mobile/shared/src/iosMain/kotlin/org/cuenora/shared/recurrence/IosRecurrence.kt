package org.cuenora.shared.recurrence

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.serialization.json.jsonPrimitive
import org.cuenora.shared.domain.BusinessDate
import org.cuenora.shared.domain.Money
import org.cuenora.shared.onboarding.iosBusinessToday
import org.cuenora.shared.repository.wireId
import org.cuenora.shared.repository.wireDate
import org.cuenora.shared.repository.writeMoney

/** Main-thread bridge to one authenticated recurrence lifetime. */
class IosRecurrence internal constructor(
    private val session: AuthenticatedRecurrenceSession,
    private val scope: CoroutineScope,
    private val refreshAccounts: (List<String>) -> Unit,
    private val refreshHistory: () -> Unit,
) {
    private enum class Read { Refresh, Rules, Occurrences }

    private var lastRead = Read.Refresh
    private var attempted = false
    private var retired = false
    private var operation: Job? = null
    private var observation: Job? = null

    fun observe(observer: (RecurrenceScreenState) -> Unit) {
        if (retired) return
        observation?.cancel()
        observation = scope.launch { session.state.collect(observer) }
    }

    fun loadIfNeeded() {
        if (attempted) return
        refresh()
    }

    fun refresh() = read(Read.Refresh)
    fun retryRead() = read(lastRead)
    fun loadMoreRules() = read(Read.Rules)
    fun loadMoreOccurrences() = read(Read.Occurrences)

    fun prepareCreate(draft: RecurrenceRuleDraft) = prepare { session.prepareCreate(draft) }
    fun prepareEdit(id: RuleId, draft: RecurrenceRuleDraft) = prepare { session.prepareEdit(id, draft) }
    fun preparePause(id: RuleId) = prepare { session.preparePause(id) }
    fun prepareResume(id: RuleId) = prepare { session.prepareResume(id) }
    fun prepareSkip(id: OccurrenceId) = prepare { session.prepareSkip(id) }
    fun preparePostpone(id: OccurrenceId, dueOn: String) = prepare { session.preparePostpone(id, dueOn) }
    fun prepareConfirm(id: OccurrenceId, actual: ActualPaymentDraft) = run { session.prepareConfirm(id, actual) }

    fun cancelReview() {
        if (!session.state.value.pendingRetry) session.dismissReview()
    }

    fun submitReviewed() = run {
        val payment = session.state.value.review as? RecurrenceReview.Confirm
        session.submitReviewed()
        refreshAfterConfirmation(payment)
    }

    fun retryPending() = run {
        val payment = session.state.value.pendingReview as? RecurrenceReview.Confirm
        session.retryPending()
        refreshAfterConfirmation(payment)
    }

    private fun refreshAfterConfirmation(payment: RecurrenceReview.Confirm?) {
        val result = session.state.value
        if (retired || payment == null || !result.writeSucceeded || result.notice == RecurrenceNotice.AccessDenied) return
        payment.actual.accountId?.let { refreshAccounts(listOf(wireId(it))) }
        refreshHistory()
    }

    fun isOverdue(value: BusinessDate): Boolean {
        val zone = session.state.value.profile?.timeZone ?: return false
        val today = iosBusinessToday(zone) ?: return false
        return wireDate(value) < today
    }

    fun occurrenceIdentity(value: OccurrenceId): String = recurrenceOccurrenceIdentity(value)
    fun ruleIdentity(value: RuleId): String = recurrenceRuleIdentity(value)
    fun dateText(value: BusinessDate): String = wireDate(value)
    fun amountText(value: Money): String = writeMoney(value).jsonPrimitive.content

    private fun read(kind: Read) = run {
        lastRead = kind
        attempted = true
        when (kind) {
            Read.Refresh -> session.refresh()
            Read.Rules -> session.loadMoreRules()
            Read.Occurrences -> session.loadMoreOccurrences()
        }
    }

    private fun canInteract() =
        !retired && operation?.isActive != true && session.state.value.notice != RecurrenceNotice.AccessDenied

    private fun prepare(action: () -> Unit) {
        if (canInteract()) action()
    }

    private fun run(action: suspend () -> Unit) {
        if (canInteract()) operation = scope.launch { action() }
    }

    internal fun retire() {
        retired = true
        session.clear()
        observation?.cancel()
        operation?.cancel()
    }
}

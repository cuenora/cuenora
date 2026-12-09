package org.cuenora.shared.savings

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.serialization.json.jsonPrimitive
import org.cuenora.shared.accounts.IosAccountRow
import org.cuenora.shared.domain.Account
import org.cuenora.shared.domain.AccountId
import org.cuenora.shared.domain.AccountStatus
import org.cuenora.shared.domain.BusinessDate
import org.cuenora.shared.domain.Money
import org.cuenora.shared.planning.ExactDecimal
import org.cuenora.shared.repository.SavingsRateCommand
import org.cuenora.shared.repository.SavingsTermsCommand
import org.cuenora.shared.repository.businessDate
import org.cuenora.shared.repository.wireDate
import org.cuenora.shared.repository.wireId
import org.cuenora.shared.repository.writeMoney

/** Main-thread bridge for the signed-in lifetime. The shared session owns validation and replay. */
class IosSavings internal constructor(
    private val session: SavingsSession,
    private val scope: CoroutineScope,
    private val refreshAccounts: (List<String>) -> Unit,
    private val refreshHistory: () -> Unit,
) {
    private var retired = false
    private var operation: Job? = null
    private var selection: Job? = null
    private var requestedAccount: Account? = null
    private var observation: Job? = null

    fun observe(observer: (SavingsState) -> Unit) {
        if (retired) return
        observation?.cancel()
        observation = scope.launch { session.state.collect(observer) }
    }

    fun open(row: IosAccountRow) {
        if (!row.isSavings || retired) return
        requestedAccount = row.account
        if (selection?.isActive == true) return
        // Reads can rotate credentials inline. Finish an active read or write, then open
        // the latest requested account without cancelling an interim credential rotation.
        selection = scope.launch {
            operation?.join()
            while (!retired) {
                val account = requestedAccount ?: break
                requestedAccount = null
                if (session.state.value.account?.id != account.id || session.state.value.stage == SavingsStage.Closed) {
                    session.open(account)
                }
            }
        }
    }

    fun reload() = run { session.state.value.account?.let { session.open(it) } }
    fun moreTerms() = run { session.moreTerms() }
    fun moreRates() = run { session.moreRates() }
    fun forecast(start: String, end: String) = run { session.forecast(start, end) }
    fun edit() { if (canInteract()) session.edit() }

    fun reviewTerms(effectiveOn: String, frequency: String, capitalize: Boolean): Boolean =
        prepare { account -> SavingsAction.Terms(account, SavingsTermsCommand(businessDate(effectiveOn), frequency, capitalize)) }

    fun reviewRate(effectiveOn: String, percent: String): Boolean =
        prepare { account -> SavingsAction.Rate(account, SavingsRateCommand(businessDate(effectiveOn), percent)) }

    fun reviewReceipt(receiver: AccountId, amount: String, date: String, description: String): Boolean =
        prepare {
            val account = requireNotNull(session.state.value.receivingAccounts.firstOrNull { it.id == receiver })
            SavingsAction.Receipt(receiver, amount, account.currency, date, description.takeUnless(String::isBlank))
        }

    fun confirm() = run {
        val before = session.state.value
        if (before.stage != SavingsStage.Review && before.stage != SavingsStage.Uncertain) return@run
        session.confirm()
        val receipt = before.action as? SavingsAction.Receipt
        if (!retired && receipt != null && session.state.value.stage == SavingsStage.Saved) {
            // Keep the open detail reachable even if the credit went to a different account.
            refreshAccounts(listOfNotNull(before.account?.id, receipt.account).distinct().map(::wireId))
            refreshHistory()
        }
    }

    fun recordedTotal(rows: List<IosAccountRow>, currency: String): String =
        ExactDecimal.sum(rows.filter { it.isSavings && it.currency == currency }.map { it.balance })

    fun accountIdentity(value: AccountId): String = wireId(value)
    fun dateText(value: BusinessDate): String = wireDate(value)
    fun amountText(value: Money): String = writeMoney(value).jsonPrimitive.content

    private fun canInteract() = !retired && selection?.isActive != true && operation?.isActive != true

    private fun prepare(action: (AccountId) -> SavingsAction): Boolean {
        val state = session.state.value
        val account = state.account ?: return false
        if (!canInteract() || state.stage != SavingsStage.Browsing || account.status != AccountStatus.ACTIVE) return false
        val command = runCatching { action(account.id) }.getOrNull() ?: return false
        session.review(command)
        return session.state.value.stage == SavingsStage.Review
    }

    private fun run(action: suspend () -> Unit) {
        if (canInteract()) operation = scope.launch { action() }
    }

    internal fun retire() {
        retired = true
        requestedAccount = null
        session.clear()
        observation?.cancel()
        selection?.cancel()
        operation?.cancel()
    }
}

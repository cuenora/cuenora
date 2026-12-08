package org.cuenora.shared.recording

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.serialization.json.jsonPrimitive
import org.cuenora.shared.domain.AccountStatus
import org.cuenora.shared.domain.AccountType
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.domain.TransactionKind
import org.cuenora.shared.repository.canonicalQuote
import org.cuenora.shared.repository.wireId
import org.cuenora.shared.repository.writeMoney
import org.cuenora.shared.validation.TransactionForm

class IosRecordingChoice internal constructor(val id: String, val name: String, val currency: String?)

/** The SwiftUI host gets form values, not the owner, credentials, command or operation key. */
class IosRecordingPresentation internal constructor(internal val source: RecordingState) {
    val stage = source.stage
    val isBusy = source.busy
    val isIncome = source.form.kind == TransactionKind.INCOME
    val isTransfer = source.form.kind == TransactionKind.TRANSFER
    val isVerified = source.profile?.emailVerified == true
    val confirmedZone = source.profile?.timeZone
    val amount = source.form.amount
    val currency = source.form.currency.name
    val date = source.form.occurredOn
    val draftDescription = source.form.description
    val accountId = source.form.accountId?.let(::wireId)
    val destinationAccountId = source.form.destinationAccountId?.let(::wireId)
    val receivedAmount = source.form.receivedAmount
    val receivedCurrency = source.form.receivedCurrency?.name
    val quotedRate = source.form.quotedRate?.takeIf { source.rateComparison != null }?.let(::canonicalQuote)
    val indicativeReceivedAmount = source.rateComparison?.indicativeReceivedAmount?.let { writeMoney(it).jsonPrimitive.content }
    val rateDifference = source.rateComparison?.difference?.let { writeMoney(it).jsonPrimitive.content }
    val rateMismatch = source.rateComparison?.mismatch == true
    val categoryId = source.form.categoryId?.let(::wireId)
    val issues = source.issues
    val notice = source.notice
    val accountsUnavailable = source.accountsUnavailable
    val categoriesUnavailable = source.categoriesUnavailable
    val accounts = source.accounts.filter { account ->
        account.status == AccountStatus.ACTIVE && (!isIncome || account.type == AccountType.NORMAL)
    }.map { IosRecordingChoice(wireId(it.id), it.name.value, it.currency.name) }
    val categories = source.categories.filter { it.kind == source.form.kind }
        .map { IosRecordingChoice(wireId(it.id), it.name, null) }
}

/** Main-thread facade owned by one signed-in lifetime. */
class IosRecording internal constructor(
    private val session: RecordingSession,
    private val scope: CoroutineScope,
    private val linkedEntryRecorded: (List<String>) -> Unit,
    private val entryRecorded: () -> Unit = {},
) {
    private var observation: Job? = null
    private var retired = false

    fun observe(observer: (IosRecordingPresentation) -> Unit) {
        if (retired) return
        observation?.cancel()
        observation = scope.launch { session.state.collect { observer(IosRecordingPresentation(it)) } }
    }

    fun begin(income: Boolean) {
        scope.launch {
            if (retired || session.state.value.stage != RecordingStage.Closed) return@launch
            if (income) session.beginIncome() else session.begin()
        }
    }

    fun beginTransfer() {
        scope.launch {
            if (retired || session.state.value.stage != RecordingStage.Closed) return@launch
            session.beginTransfer()
        }
    }

    fun retryLoad() { scope.launch { session.retryLoad() } }
    fun confirmZone(zone: String) { scope.launch { session.confirmZone(zone) } }
    fun edit() = session.edit()
    fun cancel(): Boolean {
        session.cancel()
        return session.state.value.stage == RecordingStage.Closed
    }

    fun review(
        current: IosRecordingPresentation,
        currency: String,
        amount: String,
        date: String,
        description: String?,
        accountId: String?,
        categoryId: String?,
    ) {
        if (retired || current.source !== session.state.value || current.stage != RecordingStage.Form || current.isTransfer) return
        val unit = Currency.entries.firstOrNull { it.name == currency } ?: return
        val account = accountId?.let { id ->
            current.source.accounts.firstOrNull { wireId(it.id) == id }?.id ?: return
        }
        val category = categoryId?.let { id ->
            current.source.categories.firstOrNull { wireId(it.id) == id }?.id ?: return
        }
        session.update(TransactionForm(current.source.form.kind, amount, unit, date, account, category, description))
        session.review()
    }

    fun reviewTransfer(
        current: IosRecordingPresentation,
        amount: String,
        receivedAmount: String,
        date: String,
        description: String?,
        accountId: String?,
        destinationAccountId: String?,
        quotedRate: String?,
    ) {
        if (retired || current.source !== session.state.value || current.stage != RecordingStage.Form || !current.isTransfer) return
        val source = accountId?.let { id -> current.source.accounts.firstOrNull { wireId(it.id) == id } ?: return }
        val destination = destinationAccountId?.let { id -> current.source.accounts.firstOrNull { wireId(it.id) == id } ?: return }
        val form = TransactionForm(
            kind = TransactionKind.TRANSFER,
            amount = amount,
            currency = source?.currency ?: current.source.form.currency,
            occurredOn = date,
            accountId = source?.id,
            description = description,
            destinationAccountId = destination?.id,
            receivedAmount = receivedAmount,
            receivedCurrency = destination?.currency,
            quotedRate = quotedRate,
        )
        session.update(form)
        session.review()
    }

    fun save(current: IosRecordingPresentation) {
        scope.launch {
            if (retired || current.source !== session.state.value ||
                current.stage !in setOf(RecordingStage.Review, RecordingStage.Uncertain)) return@launch
            session.save()
            if (!retired && session.state.value.stage == RecordingStage.Saved) {
                listOfNotNull(current.accountId, current.destinationAccountId).takeIf { it.isNotEmpty() }
                    ?.let(linkedEntryRecorded)
                entryRecorded()
            }
        }
    }

    internal fun retire() {
        retired = true
        observation?.cancel()
        observation = null
        session.clear()
    }
}

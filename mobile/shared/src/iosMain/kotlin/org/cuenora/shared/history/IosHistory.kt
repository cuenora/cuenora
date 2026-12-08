package org.cuenora.shared.history

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.jsonPrimitive
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.domain.Transaction
import org.cuenora.shared.domain.TransactionKind
import org.cuenora.shared.domain.TransactionState
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.repository.AccountListQuery
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.repository.TransactionAccountFilter
import org.cuenora.shared.repository.TransactionQuery
import org.cuenora.shared.repository.accountId
import org.cuenora.shared.repository.businessDate
import org.cuenora.shared.repository.categoryId
import org.cuenora.shared.repository.wireDate
import org.cuenora.shared.repository.wireId
import org.cuenora.shared.repository.writeMoney

class IosHistoryFilters(
    val from: String?,
    val through: String?,
    val currency: String?,
    val account: String?,
    val kind: String?,
    val category: String?,
) {
    internal fun query(): TransactionQuery {
        val start = from?.let(::businessDate)
        val end = through?.let(::businessDate)
        require(start == null || end == null || start <= end)
        return TransactionQuery(
            dateFrom = start,
            dateTo = end,
            currency = currency?.let(Currency::valueOf),
            account = when (account) {
                null -> null
                "none" -> TransactionAccountFilter.Accountless
                else -> TransactionAccountFilter.Linked(accountId(account))
            },
            kind = kind?.let(TransactionKind::valueOf),
            categoryId = category?.let(::categoryId),
        )
    }
}

class IosHistoryRow internal constructor(item: Transaction) {
    val id = wireId(item.id)
    val date = wireDate(item.occurredOn)
    val kind = item.kind.name
    val isVoided = item.state == TransactionState.VOIDED
    val activityDescription = item.description
    val currency = item.amount.currency.name
    val amount = writeMoney(item.amount).jsonPrimitive.content
    val receivedCurrency = item.receivedAmount?.currency?.name
    val receivedAmount = item.receivedAmount?.let { writeMoney(it).jsonPrimitive.content }
    val account = item.accountId?.let(::wireId)
    val destination = item.destinationAccountId?.let(::wireId)
    val category = item.categoryId?.let(::wireId)
}

class IosHistoryChoice internal constructor(val id: String, val name: String, val currency: String?)

enum class IosHistoryFailure { ReadUnavailable, PageUnavailable, AccessDenied }

class IosHistoryPresentation internal constructor(
    val rows: List<IosHistoryRow> = emptyList(),
    val filters: IosHistoryFilters = IosHistoryFilters(null, null, null, null, null, null),
    val hasFilters: Boolean = false,
    val hasLoaded: Boolean = false,
    val isBusy: Boolean = false,
    val canLoadMore: Boolean = false,
    val failure: IosHistoryFailure? = null,
    val accounts: List<IosHistoryChoice> = emptyList(),
    val categories: List<IosHistoryChoice> = emptyList(),
    val choicesBusy: Boolean = false,
    val choicesUnavailable: Boolean = false,
    val canLoadMoreAccounts: Boolean = false,
)

/** Main-thread, memory-only presentation scoped to a single authenticated lifetime. */
class IosHistory internal constructor(private val reader: HistoryReader, private val scope: CoroutineScope) {
    private val state = MutableStateFlow(IosHistoryPresentation())
    private var filters = state.value.filters
    private var query = TransactionQuery()
    private var cursor: String? = null
    private var accountCursor: String? = null
    private val usedCursors = mutableSetOf<String>()
    private val usedAccountCursors = mutableSetOf<String>()
    private var categoriesLoaded = false
    private var accountsLoaded = false
    private var accountPageFailed = false
    private var request: Job? = null
    private var choices: Job? = null
    private var observation: Job? = null
    private var retired = false

    fun observe(observer: (IosHistoryPresentation) -> Unit) {
        if (retired) return
        observation?.cancel()
        observation = scope.launch { state.collect(observer) }
    }

    fun loadIfNeeded() {
        val current = state.value
        if (!current.hasLoaded && current.failure == null) load(append = false)
    }

    fun refresh(onFinished: () -> Unit) {
        load(append = false)?.invokeOnCompletion { onFinished() } ?: onFinished()
    }
    fun loadMore() { load(append = true) }
    fun retry() { load(append = state.value.failure == IosHistoryFailure.PageUnavailable) }
    fun loadMoreAccounts() = loadChoices(append = true)
    fun retryChoices() = loadChoices(append = accountPageFailed)
    fun loadChoicesIfNeeded() {
        if (!state.value.choicesUnavailable) loadChoices(append = false)
    }

    fun apply(draft: IosHistoryFilters): Boolean {
        if (retired || state.value.failure == IosHistoryFailure.AccessDenied) return false
        val updated = try { draft.query() } catch (_: IllegalArgumentException) { return false }
        if (updated != query) {
            filters = draft
            query = updated
            request?.cancel()
            request = null
            load(append = false)
        }
        return true
    }

    internal fun refreshAfterPosting() {
        val previous = state.value
        if (!previous.hasLoaded && !previous.isBusy && previous.failure == null) return
        request?.cancel()
        request = null
        load(append = false)
    }

    internal fun invalidateAccounts() {
        if (retired || state.value.failure == IosHistoryFailure.AccessDenied) return
        val wasOpened = accountsLoaded || choices?.isActive == true || state.value.choicesUnavailable
        choices?.cancel()
        choices = null
        accountsLoaded = false
        accountPageFailed = false
        accountCursor = null
        usedAccountCursors.clear()
        render(accounts = emptyList(), choicesBusy = false, choicesUnavailable = false)
        if (wasOpened) loadChoicesIfNeeded()
    }

    internal fun retire() {
        retired = true
        observation?.cancel()
        observation = null
        discard()
    }

    private fun load(append: Boolean): Job? {
        if (retired || request?.isActive == true) return null
        val boundary = if (append) cursor ?: return null else null
        if (!append) {
            cursor = null
            usedCursors.clear()
        }
        val visible = if (append) state.value.rows else emptyList()
        render(rows = visible, loaded = append, busy = true, failure = null)
        return scope.launch {
            val result = reader.list(query.copy(cursor = boundary))
            currentCoroutineContext().ensureActive()
            when (result) {
                is RepositoryResult.Success -> {
                    val page = result.value
                    val next = page.nextCursor
                    if (badCursor(next, boundary, usedCursors, page.items.isEmpty())) {
                        pageFailed(append)
                    } else {
                        boundary?.let(usedCursors::add)
                        cursor = next
                        val added = page.items.map { IosHistoryRow(it.transaction) }
                        render(rows = (visible + added).distinctBy { it.id }, loaded = true, busy = false)
                        loadChoicesIfNeeded()
                    }
                }
                is RepositoryResult.Failure -> {
                    if (result.error.denied()) deny() else pageFailed(append)
                }
            }
        }.also { request = it }
    }

    private fun loadChoices(append: Boolean) {
        if (retired || choices?.isActive == true || state.value.failure == IosHistoryFailure.AccessDenied) return
        val boundary = if (append) accountCursor ?: return else null
        if (!append && accountsLoaded && categoriesLoaded) return
        render(choicesBusy = true, choicesUnavailable = false)
        accountPageFailed = false
        choices = scope.launch {
            var unavailable = false
            if (append || !accountsLoaded) {
                when (val result = reader.accounts(AccountListQuery(limit = 100, cursor = boundary))) {
                    is RepositoryResult.Success -> {
                        currentCoroutineContext().ensureActive()
                        val page = result.value
                        if (badCursor(page.nextCursor, boundary, usedAccountCursors, page.items.isEmpty())) {
                            unavailable = true
                            accountPageFailed = append
                        } else {
                            boundary?.let(usedAccountCursors::add)
                            accountCursor = page.nextCursor
                            accountsLoaded = true
                            val added = page.items.map {
                                IosHistoryChoice(wireId(it.account.id), it.account.name.value, it.account.currency.name)
                            }
                            render(accounts = (state.value.accounts + added).distinctBy { it.id })
                        }
                    }
                    is RepositoryResult.Failure -> {
                        currentCoroutineContext().ensureActive()
                        if (result.error.denied()) { deny(); return@launch }
                        unavailable = true
                        accountPageFailed = append
                    }
                }
            }
            if (!categoriesLoaded) {
                val result = reader.categories()
                currentCoroutineContext().ensureActive()
                when (result) {
                    is RepositoryResult.Success -> {
                        categoriesLoaded = true
                        render(categories = result.value.map { IosHistoryChoice(wireId(it.id), it.name, null) })
                    }
                    is RepositoryResult.Failure -> {
                        if (result.error.denied()) { deny(); return@launch }
                        unavailable = true
                    }
                }
            }
            render(choicesBusy = false, choicesUnavailable = unavailable)
        }
    }

    private fun pageFailed(append: Boolean) {
        val failure = if (append) IosHistoryFailure.PageUnavailable else IosHistoryFailure.ReadUnavailable
        render(busy = false, failure = failure)
    }

    private fun deny() {
        discard()
        render(failure = IosHistoryFailure.AccessDenied)
    }

    private fun discard() {
        request?.cancel()
        request = null
        choices?.cancel()
        choices = null
        cursor = null
        accountCursor = null
        usedCursors.clear()
        usedAccountCursors.clear()
        categoriesLoaded = false
        accountsLoaded = false
        accountPageFailed = false
        state.value = IosHistoryPresentation()
        filters = state.value.filters
        query = TransactionQuery()
    }

    private fun render(
        rows: List<IosHistoryRow> = state.value.rows,
        loaded: Boolean = state.value.hasLoaded,
        busy: Boolean = state.value.isBusy,
        failure: IosHistoryFailure? = state.value.failure,
        accounts: List<IosHistoryChoice> = state.value.accounts,
        categories: List<IosHistoryChoice> = state.value.categories,
        choicesBusy: Boolean = state.value.choicesBusy,
        choicesUnavailable: Boolean = state.value.choicesUnavailable,
    ) {
        state.value = IosHistoryPresentation(
            rows, filters, query != TransactionQuery(), loaded, busy, cursor != null, failure,
            accounts, categories, choicesBusy, choicesUnavailable, accountCursor != null,
        )
    }

    private fun ApiFailure.denied() = (this as? ApiFailure.Http)?.status in setOf(401, 403)

    private fun badCursor(next: String?, current: String?, seen: Set<String>, empty: Boolean) =
        next != null && (next.isBlank() || next == current || next in seen || empty)
}

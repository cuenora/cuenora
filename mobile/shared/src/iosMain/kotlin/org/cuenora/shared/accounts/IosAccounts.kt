package org.cuenora.shared.accounts

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.jsonPrimitive
import org.cuenora.shared.domain.AccountStatus
import org.cuenora.shared.domain.AccountType
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.repository.AccountListQuery
import org.cuenora.shared.repository.AccountWithBalance
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.repository.wireId
import org.cuenora.shared.repository.writeMoney

/** Read-only projection. The owner and cursor remain in the authenticated Kotlin layer. */
class IosAccountRow internal constructor(item: AccountWithBalance) {
    internal val account = item.account
    val id = wireId(account.id)
    val name = item.account.name.value
    val currency = item.account.currency.name
    val balance = writeMoney(item.balance).jsonPrimitive.content
    val isSavings = item.account.type == AccountType.SAVINGS
    val isArchived = item.account.status == AccountStatus.ARCHIVED
}

enum class IosAccountsFailure { ReadUnavailable, PageUnavailable, AccessDenied }

class IosAccountsPresentation internal constructor(
    val rows: List<IosAccountRow>,
    val hasLoaded: Boolean,
    val isBusy: Boolean,
    val canLoadMore: Boolean,
    val failure: IosAccountsFailure?,
)

/** Main-thread presentation for one authenticated lifetime. Reads run outside tab cancellation. */
class IosAccounts internal constructor(
    private val reader: AccountReader,
    private val scope: CoroutineScope,
) {
    private data class State(
        val rows: List<IosAccountRow> = emptyList(),
        val cursor: String? = null,
        val loaded: Boolean = false,
        val busy: Boolean = false,
        val failure: IosAccountsFailure? = null,
    )

    private val state = MutableStateFlow(State())
    private val consumedCursors = mutableSetOf<String>()
    private var observation: Job? = null
    private var generation = 0L
    private var retired = false

    fun observe(observer: (IosAccountsPresentation) -> Unit) {
        observation?.cancel()
        observation = scope.launch {
            state.collect { current ->
                observer(IosAccountsPresentation(
                    current.rows, current.loaded, current.busy, current.cursor != null, current.failure,
                ))
            }
        }
    }

    fun loadIfNeeded() {
        scope.launch {
            val current = state.value
            if (!current.loaded && current.failure == null) load(append = false)
        }
    }

    fun refresh(onFinished: () -> Unit) {
        scope.launch {
            try {
                load(append = false)
            } finally {
                onFinished()
            }
        }
    }

    fun loadMore() { scope.launch { load(append = true) } }

    fun retry() {
        scope.launch { load(append = state.value.failure == IosAccountsFailure.PageUnavailable) }
    }

    /** The first account was acknowledged; an old empty list is no longer authoritative. */
    internal fun invalidate() {
        if (retired) return
        val wasOpened = state.value.let { it.loaded || it.busy || it.failure != null }
        reset()
        if (wasOpened) loadIfNeeded()
    }

    /** Refresh the server balance without losing a linked detail from an already loaded page. */
    internal fun refreshAfterPosting(accountIds: List<String>) {
        if (retired) return
        val before = state.value
        if (!before.loaded && !before.busy) return
        val visibleAffected = before.rows.mapNotNull { it.id.takeIf(accountIds::contains) }.toSet()
        val pageBudget = if (visibleAffected.isEmpty()) 0 else consumedCursors.size
        reset()
        val refreshGeneration = generation
        scope.launch {
            if (!isCurrent(refreshGeneration)) return@launch
            load(append = false)
            repeat(pageBudget) {
                val current = state.value
                if (!isCurrent(refreshGeneration) || current.busy || current.failure != null ||
                    current.cursor == null || visibleAffected.all { id -> current.rows.any { it.id == id } }) return@launch
                load(append = true)
            }
        }
    }

    internal fun retire() {
        retired = true
        reset()
        observation?.cancel()
        observation = null
    }

    private fun reset() {
        generation++
        consumedCursors.clear()
        state.value = State()
    }

    private suspend fun load(append: Boolean) {
        val previous = state.value
        if (retired || previous.busy) return
        val cursor = if (append) previous.cursor ?: return else null
        val requestedGeneration = generation
        if (!append) consumedCursors.clear()
        state.value = (if (append) previous else State()).copy(busy = true, failure = null)
        try {
            val result = reader.list(AccountListQuery(limit = 20, cursor = cursor))
            if (!isCurrent(requestedGeneration)) return
            when (result) {
                is RepositoryResult.Success -> {
                    val page = result.value
                    val next = page.nextCursor
                    if (next != null &&
                        (next.isBlank() || next == cursor || next in consumedCursors || page.items.isEmpty())) {
                        fail(append)
                    } else {
                        if (cursor != null) consumedCursors += cursor
                        val retained = if (append) previous.rows else emptyList()
                        state.value = State(
                            rows = (retained + page.items.map(::IosAccountRow)).distinctBy { it.id },
                            cursor = next,
                            loaded = true,
                        )
                    }
                }
                is RepositoryResult.Failure -> {
                    if ((result.error as? ApiFailure.Http)?.status in setOf(401, 403)) {
                        consumedCursors.clear()
                        state.value = State(failure = IosAccountsFailure.AccessDenied)
                    } else fail(append)
                }
            }
        } finally {
            if (isCurrent(requestedGeneration) && state.value.busy) {
                state.value = state.value.copy(busy = false)
            }
        }
    }

    private fun fail(append: Boolean) {
        state.value = if (append) {
            state.value.copy(busy = false, failure = IosAccountsFailure.PageUnavailable)
        } else {
            State(failure = IosAccountsFailure.ReadUnavailable)
        }
    }

    private fun isCurrent(requestedGeneration: Long) = !retired && requestedGeneration == generation
}

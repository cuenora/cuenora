package org.cuenora.shared.history

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import org.cuenora.shared.domain.BusinessDate
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.domain.Money
import org.cuenora.shared.domain.Transaction
import org.cuenora.shared.domain.TransactionId
import org.cuenora.shared.domain.TransactionKind
import org.cuenora.shared.domain.TransactionState
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.repository.AccountListQuery
import org.cuenora.shared.repository.AccountWithBalance
import org.cuenora.shared.repository.CatalogCategory
import org.cuenora.shared.repository.Page
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.repository.TransactionAccountFilter
import org.cuenora.shared.repository.TransactionQuery
import org.cuenora.shared.repository.TransactionRecord
import org.cuenora.shared.repository.accountId
import org.cuenora.shared.repository.categoryId
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

@OptIn(ExperimentalCoroutinesApi::class)
class IosHistoryTest {
    @Test
    fun onlyValidFiltersReplaceTheQueryAndObsoletePagesNeverReplaceNewRows() = runTest {
        val stale = CompletableDeferred<RepositoryResult<Page<TransactionRecord>>>()
        val queries = mutableListOf<TransactionQuery>()
        val browser = IosHistory(reader { query ->
            queries += query
            if (queries.size == 1) withContext(NonCancellable) { stale.await() }
            else page(2, "Current", "next-page")
        }, backgroundScope)
        lateinit var state: IosHistoryPresentation
        browser.observe { state = it }
        browser.loadIfNeeded()
        runCurrent()

        val invalid = IosHistoryFilters("2026-03-01", "2026-02-01", null, null, null, null)
        assertFalse(browser.apply(invalid))
        runCurrent()
        assertEquals(1, queries.size)

        val account = "00000000-0000-4000-8000-000000000011"
        val category = "00000000-0000-4000-8000-000000000012"
        assertTrue(browser.apply(IosHistoryFilters("2024-02-29", "2026-02-01", "EUR", account, "EXPENSE", category)))
        runCurrent()
        assertEquals(
            TransactionQuery(
                dateFrom = BusinessDate(2024, 2, 29), dateTo = BusinessDate(2026, 2, 1),
                categoryId = categoryId(category), account = TransactionAccountFilter.Linked(accountId(account)),
                kind = TransactionKind.EXPENSE, currency = Currency.EUR,
            ),
            queries.last(),
        )
        stale.complete(page(1, "Stale", "stale-cursor"))
        runCurrent()
        assertEquals("Current", state.rows.single().activityDescription)
        assertEquals("92233720368547758.07", state.rows.single().amount)

        browser.loadMore()
        runCurrent()
        assertEquals(queries[1].copy(cursor = "next-page"), queries.last())
        assertEquals(IosHistoryFailure.PageUnavailable, state.failure)
        assertEquals("Current", state.rows.single().activityDescription)
    }

    @Test
    fun denialClearsPriorPagesAndRetirementPreventsAnyFurtherPublication() = runTest {
        val late = CompletableDeferred<RepositoryResult<Page<TransactionRecord>>>()
        val cursors = mutableListOf<String?>()
        val browser = IosHistory(reader { query ->
            cursors += query.cursor
            when (cursors.size) {
                1 -> page(1, "Previous", "next-page")
                2 -> RepositoryResult.Failure(ApiFailure.Http(403, null, null, null))
                else -> withContext(NonCancellable) { late.await() }
            }
        }, backgroundScope)
        lateinit var state: IosHistoryPresentation
        browser.observe { state = it }
        browser.loadIfNeeded()
        runCurrent()
        browser.loadMore()
        runCurrent()
        assertEquals(IosHistoryFailure.AccessDenied, state.failure)
        assertTrue(state.rows.isEmpty())
        assertFalse(state.canLoadMore)

        browser.retry()
        runCurrent()
        assertNull(cursors.last())
        browser.retire()
        late.complete(page(2, "Retired owner"))
        browser.loadIfNeeded()
        runCurrent()
        assertTrue(state.rows.isEmpty())
        assertEquals(listOf(null, "next-page", null), cursors)
    }

    @Test
    fun recordingAcknowledgementReloadsActiveFiltersFromTheFirstPageOnlyAfterOpening() = runTest {
        val queries = mutableListOf<TransactionQuery>()
        val browser = IosHistory(reader { query ->
            queries += query
            page(queries.size.toLong(), "Snapshot", if (query.cursor == null) "next-page" else null)
        }, backgroundScope)
        browser.refreshAfterPosting()
        runCurrent()
        assertTrue(queries.isEmpty())

        assertTrue(browser.apply(IosHistoryFilters(null, null, null, "none", null, null)))
        runCurrent()
        browser.loadMore()
        runCurrent()
        browser.refreshAfterPosting()
        runCurrent()

        assertEquals(listOf(null, "next-page", null), queries.map { it.cursor })
        assertTrue(queries.all { it.account == TransactionAccountFilter.Accountless })
    }

    private fun reader(list: suspend (TransactionQuery) -> RepositoryResult<Page<TransactionRecord>>) =
        object : HistoryReader {
            override suspend fun list(query: TransactionQuery) = list(query)
            override suspend fun accounts(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> =
                RepositoryResult.Success(Page(emptyList(), null))
            override suspend fun categories(): RepositoryResult<List<CatalogCategory>> =
                RepositoryResult.Success(emptyList())
        }

    private fun page(id: Long, name: String, cursor: String? = null) =
        RepositoryResult.Success(Page(listOf(TransactionRecord(Transaction(
            TransactionId(0, id), TransactionKind.EXPENSE, TransactionState.POSTED,
            Money(Long.MAX_VALUE, Currency.EUR), BusinessDate(2026, 1, 21), description = name,
        ))), cursor))
}

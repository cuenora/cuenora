package org.cuenora.shared.accounts

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.cuenora.shared.domain.Account
import org.cuenora.shared.domain.AccountId
import org.cuenora.shared.domain.AccountName
import org.cuenora.shared.domain.AccountStatus
import org.cuenora.shared.domain.AccountType
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.domain.Money
import org.cuenora.shared.domain.OwnerId
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.repository.AccountListQuery
import org.cuenora.shared.repository.AccountWithBalance
import org.cuenora.shared.repository.Page
import org.cuenora.shared.repository.RepositoryResult
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

@OptIn(ExperimentalCoroutinesApi::class)
class IosAccountsTest {
    @Test
    fun invalidationReloadsAndRejectsLateSnapshotWithoutCancellingItsRead() = runTest {
        val older = CompletableDeferred<RepositoryResult<Page<AccountWithBalance>>>()
        var calls = 0
        val browser = IosAccounts(object : AccountReader {
            override suspend fun list(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> {
                assertNull(query.cursor)
                return if (++calls == 1) older.await() else page(row(2, "New snapshot", -5))
            }
        }, backgroundScope)
        lateinit var latest: IosAccountsPresentation
        browser.observe { latest = it }
        browser.loadIfNeeded()
        runCurrent()
        assertTrue(latest.isBusy)

        browser.invalidate()
        runCurrent()
        assertEquals("New snapshot", latest.rows.single().name)
        assertFalse(older.isCancelled)

        older.complete(page(row(1, "Stale snapshot", 1200)))
        runCurrent()
        assertEquals("New snapshot", latest.rows.single().name)
        assertEquals("-0.05", latest.rows.single().balance)
        assertEquals(2, calls)
    }

    @Test
    fun retirementDoesNotPublishALatePageOrStartAnotherRead() = runTest {
        val response = CompletableDeferred<RepositoryResult<Page<AccountWithBalance>>>()
        var calls = 0
        val wasPublished = mutableListOf<String>()
        val browser = IosAccounts(object : AccountReader {
            override suspend fun list(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> {
                calls++
                return response.await()
            }
        }, backgroundScope)
        browser.observe { state -> wasPublished += state.rows.map { it.name } }
        browser.loadIfNeeded()
        runCurrent()

        browser.retire()
        response.complete(page(row(1, "Retired owner", 1200)))
        browser.loadIfNeeded()
        runCurrent()
        assertTrue(wasPublished.isEmpty())
        assertFalse(response.isCancelled)
        assertEquals(1, calls)
    }

    @Test
    fun cursorLoopKeepsPriorRowsAndRetryUsesTheSameCursor() = runTest {
        val cursors = mutableListOf<String?>()
        val first = row(1, "First", -1234)
        val second = row(2, "Second", Long.MAX_VALUE)
        val browser = IosAccounts(object : AccountReader {
            override suspend fun list(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> {
                cursors += query.cursor
                return when (cursors.size) {
                    1 -> page(first, cursor = "page-2")
                    2 -> page(second, cursor = "page-2")
                    else -> page(first, second)
                }
            }
        }, backgroundScope)
        lateinit var latest: IosAccountsPresentation
        browser.observe { latest = it }
        browser.loadIfNeeded()
        runCurrent()
        browser.loadMore()
        runCurrent()
        assertEquals(IosAccountsFailure.PageUnavailable, latest.failure)
        assertEquals(listOf("First"), latest.rows.map { it.name })
        assertTrue(latest.canLoadMore)

        browser.retry()
        runCurrent()
        assertEquals(listOf(null, "page-2", "page-2"), cursors)
        assertEquals(listOf("First", "Second"), latest.rows.map { it.name })
        assertEquals("92233720368547758.07", latest.rows.last().balance)
        assertFalse(latest.canLoadMore)
        assertNull(latest.failure)
    }

    @Test
    fun deniedAppendClearsVisibleRowsAndRetriesFromPageOne() = runTest {
        val cursors = mutableListOf<String?>()
        val browser = IosAccounts(object : AccountReader {
            override suspend fun list(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> {
                cursors += query.cursor
                return when (cursors.size) {
                    1 -> page(row(1, "Previous page", 1200), cursor = "page-2")
                    2 -> RepositoryResult.Failure(ApiFailure.Http(403, null, null, null))
                    else -> page(row(2, "New first page", -5))
                }
            }
        }, backgroundScope)
        lateinit var latest: IosAccountsPresentation
        browser.observe { latest = it }
        browser.loadIfNeeded()
        runCurrent()
        assertTrue(latest.canLoadMore)
        assertEquals("Previous page", latest.rows.single().name)

        browser.loadMore()
        runCurrent()
        assertEquals(IosAccountsFailure.AccessDenied, latest.failure)
        assertTrue(latest.rows.isEmpty())
        assertFalse(latest.canLoadMore)
        assertFalse(latest.hasLoaded)

        browser.retry()
        runCurrent()
        assertEquals(listOf(null, "page-2", null), cursors)
        assertEquals("New first page", latest.rows.single().name)
        assertNull(latest.failure)
    }

    @Test
    fun recordingRefreshRestoresTheLinkedAccountOnAnAlreadyLoadedPage() = runTest {
        val cursors = mutableListOf<String?>()
        var recorded = false
        val browser = IosAccounts(object : AccountReader {
            override suspend fun list(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> {
                cursors += query.cursor
                return if (query.cursor == null) page(row(1, "First page", 1200), cursor = "second")
                else page(row(2, "Linked account", if (recorded) 1500 else 1000), cursor = "third")
            }
        }, backgroundScope)
        lateinit var latest: IosAccountsPresentation
        browser.observe { latest = it }
        browser.loadIfNeeded()
        runCurrent()
        browser.loadMore()
        runCurrent()
        val firstAccount = latest.rows.first()
        val account = latest.rows.last()
        assertEquals("10.00", account.balance)

        recorded = true
        browser.refreshAfterPosting(listOf(firstAccount.id, account.id))
        runCurrent()

        assertEquals(listOf(null, "second", null, "second"), cursors)
        assertEquals("15.00", latest.rows.single { it.id == account.id }.balance)
        assertTrue(latest.canLoadMore)
    }

    private fun page(vararg rows: AccountWithBalance, cursor: String? = null) =
        RepositoryResult.Success(Page(rows.toList(), cursor))

    private fun row(id: Long, name: String, minorUnits: Long) = AccountWithBalance(
        Account(AccountId(0, id), OwnerId(0, 7), AccountName(name), AccountType.NORMAL, Currency.SEK, AccountStatus.ACTIVE),
        Money(minorUnits, Currency.SEK),
    )
}

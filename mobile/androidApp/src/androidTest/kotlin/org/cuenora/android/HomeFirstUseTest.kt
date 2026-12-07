package org.cuenora.android

import androidx.compose.material3.Text
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.v2.createComposeRule
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.launch
import org.cuenora.android.ui.CuenoraTheme
import org.cuenora.android.ui.HomeFirstUse
import org.cuenora.shared.domain.*
import org.cuenora.shared.history.HistoryReader
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.repository.*
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import java.util.concurrent.atomic.AtomicBoolean

class HomeFirstUseTest {
    @get:Rule val compose = createComposeRule()

    private val actions = mutableListOf<String>()
    private val revision = mutableIntStateOf(0)
    private val showHome = mutableStateOf(true)
    private val accountlessExpense = TransactionRecord(Transaction(
        TransactionId(0, 1), TransactionKind.EXPENSE, TransactionState.POSTED,
        Money(1200, Currency.SEK), BusinessDate(2026, 12, 1),
    ))

    private class History(var records: RepositoryResult<Page<TransactionRecord>>) : HistoryReader {
        var firstRead: (suspend () -> RepositoryResult<Page<TransactionRecord>>)? = null
        override suspend fun list(query: TransactionQuery): RepositoryResult<Page<TransactionRecord>> {
            assertEquals(TransactionQuery(limit = 1), query)
            val read = firstRead
            firstRead = null
            return read?.invoke() ?: records
        }
        override suspend fun accounts(query: AccountListQuery): RepositoryResult<Page<AccountWithBalance>> {
            assertEquals(AccountListQuery(limit = 1), query)
            return RepositoryResult.Success(Page(emptyList(), null))
        }
        override suspend fun categories(): RepositoryResult<List<CatalogCategory>> = error("Unexpected category read")
    }

    private fun render(history: History) {
        compose.setContent {
            val scope = rememberCoroutineScope()
            CuenoraTheme {
                if (showHome.value) HomeFirstUse(true, history, revision.intValue,
                    { action -> scope.launch { action() } }, { actions += "add" }, true,
                    { actions += "income" }, { actions += "expense" },
                    { actions += "transactions" }, { actions += "recurrence" },
                ) { Text("Recorded overview") }
            }
        }
    }

    @Test fun anEmptyOwnerCanAddAnAccountOrStartEachAccountlessFlow() {
        render(History(RepositoryResult.Success(Page(emptyList(), null))))

        compose.onNodeWithText("Your overview starts here").assertIsDisplayed()
        for (label in listOf("Add account", "Record income", "Record expense", "View transactions", "View recurrence")) {
            compose.onNodeWithText(label).performScrollTo().performClick()
        }
        compose.runOnIdle { assertEquals(listOf("add", "income", "expense", "transactions", "recurrence"), actions) }
    }

    @Test fun anAccountlessRecordRestoresTheRecordedOverviewAfterRefresh() {
        val history = History(RepositoryResult.Success(Page(emptyList(), null)))
        render(history)
        compose.onNodeWithText("Your overview starts here").assertIsDisplayed()

        compose.runOnIdle {
            history.records = RepositoryResult.Success(Page(listOf(accountlessExpense), null))
            revision.intValue++
        }

        compose.onNodeWithText("Recorded overview").assertIsDisplayed()
        compose.onNodeWithText("Your overview starts here").assertDoesNotExist()
    }

    @Test fun anUnavailableHistoryIsNotTreatedAsFirstUse() {
        render(History(RepositoryResult.Failure(ApiFailure.Http(503, null, null, null))))
        compose.onNodeWithText("Recorded overview").assertIsDisplayed()
        compose.onNodeWithText("Your overview starts here").assertDoesNotExist()
    }

    @Test fun leavingHomeDoesNotCancelTheAuthorizedReadOrPublishItsLateResult() {
        val release = CompletableDeferred<Unit>()
        val started = AtomicBoolean()
        val completed = AtomicBoolean()
        val history = History(RepositoryResult.Success(Page(listOf(accountlessExpense), null))).apply {
            firstRead = {
                started.set(true)
                release.await()
                completed.set(true)
                RepositoryResult.Success(Page(emptyList(), null))
            }
        }
        render(history)
        compose.waitUntil(5_000) { started.get() }
        compose.runOnIdle { showHome.value = false }
        compose.onNodeWithText("Loading overview…").assertDoesNotExist()
        compose.runOnIdle { showHome.value = true }
        compose.onNodeWithText("Recorded overview").assertIsDisplayed()

        release.complete(Unit)
        compose.waitUntil(5_000) { completed.get() }
        compose.onNodeWithText("Recorded overview").assertIsDisplayed()
        compose.onNodeWithText("Your overview starts here").assertDoesNotExist()
    }
}

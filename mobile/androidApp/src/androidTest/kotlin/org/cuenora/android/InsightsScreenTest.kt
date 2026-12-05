package org.cuenora.android

import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.v2.createComposeRule
import kotlinx.coroutines.launch
import org.cuenora.android.ui.*
import org.cuenora.shared.domain.*
import org.cuenora.shared.history.HistoryReader
import org.cuenora.shared.insights.*
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.planning.AccountPlanning
import org.cuenora.shared.planning.PlanningAccount
import org.cuenora.shared.planning.PlanningReader
import org.cuenora.shared.planning.PlanningSession
import org.cuenora.shared.repository.*
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Rule
import org.junit.Test

class InsightsScreenTest {
    @get:Rule val compose = createComposeRule()
    private val range = InsightsDateRange("2024-02-01", "2024-02-29")
    private var opened: Triple<String, String, CategoryId?>? = null
    private var balanceReads = 0
    private var destination: String? = null
    private val categoryId = CategoryId(0, 1)
    private val historyQueries = mutableListOf<TransactionQuery>()
    private val linkedAccount = AccountId(0, 1)
    private var denyNextPage = false
    private fun expense(id: Long, description: String, category: CategoryId? = categoryId) = Transaction(
        TransactionId(0, id), TransactionKind.EXPENSE, TransactionState.POSTED, Money(10000, Currency.SEK),
        BusinessDate(2024, 2, 1), categoryId = category, description = description,
    )
    private val history = object : HistoryReader {
        override suspend fun list(query: TransactionQuery): RepositoryResult<Page<TransactionRecord>> {
            historyQueries += query
            if (denyNextPage && query.cursor != null) {
                return RepositoryResult.Failure(ApiFailure.Http(403, null, null, null))
            }
            val grocery = expense(1, "Market purchase")
            return RepositoryResult.Success(when {
                query.categoryId != null -> Page(listOf(
                    grocery,
                    expense(2, "Linked purchase").copy(accountId = linkedAccount, occurredOn = BusinessDate(2024, 2, 29)),
                    expense(3, "Do not show void").copy(state = TransactionState.VOIDED),
                    expense(4, "Do not show euro").copy(amount = Money(10000, Currency.EUR)),
                    expense(5, "Do not show income").copy(kind = TransactionKind.INCOME),
                    expense(6, "Do not show uncategorized", null),
                    expense(7, "Do not show outside period").copy(occurredOn = BusinessDate(2024, 3, 1)),
                ).map { TransactionRecord(it) }, if (denyNextPage) "after-grocery" else null)
                query.cursor == null -> Page(listOf(TransactionRecord(grocery)), "after-grocery")
                else -> Page(listOf(TransactionRecord(expense(8, "Uncategorized expense", null))), null)
            })
        }

        override suspend fun accounts(query: AccountListQuery) = RepositoryResult.Success(Page(listOf(
            AccountWithBalance(Account(linkedAccount, OwnerId(0, 1), AccountName("Checking"), AccountType.NORMAL,
                Currency.SEK, AccountStatus.ACTIVE), Money(0, Currency.SEK)),
        ), null))

        override suspend fun categories() =
            RepositoryResult.Success(listOf(CatalogCategory(categoryId, "groceries", TransactionKind.EXPENSE, "Groceries")))
    }

    private fun scrollCategoryTo(matcher: SemanticsMatcher) =
        compose.onNodeWithTag("insights-category-detail").performScrollToNode(matcher)

    private fun render(withSpending: Boolean = false, snapshot: AccountPlanning? = null) {
        val reader = InsightsReader { requested ->
            val selected = requested ?: range
            RepositoryResult.Success(InsightsReport(selected, listOf(
                if (withSpending) InsightsCurrencyReport(Currency.SEK, "2000.00", "500.00", "1500.00",
                    emptyList(), listOf(InsightsCategory(CategoryId(0, 1), "groceries", "Groceries", "300.00", "60.00"),
                        InsightsCategory(null, null, null, "200.00", "40.00")))
                else InsightsCurrencyReport(Currency.SEK, "12.30", "0.00", "12.30",
                    listOf(InsightsMonth("2024-02", selected.dateFrom, selected.dateTo, "12.30", "0.00", "12.30")),
                    listOf(InsightsCategory(null, null, null, "0.00", null))),
                InsightsCurrencyReport(Currency.EUR, "0.00", "0.00", "0.00", emptyList(), emptyList()),
                InsightsCurrencyReport(Currency.USD, "0.00", "0.00", "0.00", emptyList(), emptyList()),
            )))
        }
        val session = InsightsSession(reader)
        val planning = snapshot?.let { balances ->
            PlanningSession(object : PlanningReader {
                override suspend fun load(through: BusinessDate?): RepositoryResult<AccountPlanning> {
                    assertEquals(null, through)
                    balanceReads++
                    return RepositoryResult.Success(balances)
                }
            })
        }
        compose.setContent {
            val scope = rememberCoroutineScope()
            CuenoraTheme {
                InsightsScreen(session, { action -> scope.launch { action() } }, history, planning = planning,
                    onAccounts = { destination = "Accounts" }, onSavings = { destination = "Savings" },
                ) { from, to, category -> opened = Triple(from, to, category) }
            }
        }
    }

    @Test fun showsRangeCurrencyTotalsZeroStateAndExplicitReportBoundaries() {
        render()
        compose.onNodeWithText("2024-02-01 through 2024-02-29", substring = true).assertExists()
        compose.onNode(hasText("SEK 12.30") and hasAnyAncestor(hasTestTag("insights-income"))).assertExists()
        compose.onNode(hasText("SEK 0.00") and hasAnyAncestor(hasTestTag("insights-spending"))).assertExists()
        compose.onNodeWithText("No percentage distribution for zero category spending.").assertExists()
        compose.onNodeWithText("include accountless activity", substring = true).assertExists()
        compose.onNodeWithText("separate by currency", substring = true).assertExists()
    }

    @Test fun periodAndMonthlyLinksStillOpenBroaderDateFilteredHistory() {
        render()
        compose.onNodeWithText("Open broader transaction history for these dates").performScrollTo().performClick()
        compose.runOnIdle {
            assertEquals(Triple("2024-02-01", "2024-02-29", null), opened)
            opened = null
        }
        compose.onNodeWithTag("insights-month-2024-02").performScrollTo().performClick()
        compose.runOnIdle { assertEquals(Triple("2024-02-01", "2024-02-29", null), opened) }
    }

    @Test fun categoryDetailShowsTheSelectedReportContextAndOpensItsRecord() {
        render(withSpending = true)
        compose.onNodeWithTag("insights-category-groceries").performScrollTo().performClick()
        compose.onNodeWithTag("insights-category-detail").assertIsDisplayed()
        compose.onNodeWithText("2024-02-01 through 2024-02-29 · SEK").assertExists()
        compose.onNodeWithText("60% of SEK 500.00 total spending").assertExists()
        compose.onNodeWithText("Contributing transactions").assertExists()
        scrollCategoryTo(hasText("Account: Checking"))
        compose.onNodeWithText("Account: Checking").assertIsDisplayed()
        assertThrows(AssertionError::class.java) { scrollCategoryTo(hasText("Do not show", substring = true)) }
        val contributor = hasTestTag("insights-contributor-${TransactionId(0, 1)}")
        scrollCategoryTo(contributor)
        compose.onNode(hasText("View transaction") and hasAnyAncestor(contributor)).performClick()
        compose.onNodeWithTag("transaction-detail").assertIsDisplayed()
        compose.onNodeWithText("No account assigned").assertExists()
        compose.onNodeWithText("← Groceries").performClick()
        compose.onNodeWithTag("insights-category-detail").assertIsDisplayed()
        scrollCategoryTo(hasText("← Insights"))
        compose.onNodeWithText("← Insights").performClick()
        compose.onNodeWithText("Currency: SEK").performScrollTo().assertIsDisplayed()
        compose.runOnIdle {
            assertEquals(null, opened)
            assertEquals(listOf(TransactionQuery(limit = 20, dateFrom = BusinessDate(2024, 2, 1),
                dateTo = BusinessDate(2024, 2, 29), categoryId = categoryId, kind = TransactionKind.EXPENSE,
                currency = Currency.SEK)), historyQueries)
        }
    }

    @Test fun uncategorizedDetailKeepsPagingWhenTheFirstPageHasNoContributors() {
        render(withSpending = true)
        compose.onNodeWithTag("insights-category-uncategorized").performScrollTo().performClick()
        scrollCategoryTo(hasText("Load more transactions"))
        compose.onNodeWithText("No matching transactions").assertDoesNotExist()
        compose.onNodeWithText("Load more transactions").performClick()
        scrollCategoryTo(hasText("Uncategorized expense"))
        compose.onNodeWithText("Uncategorized expense").assertExists()
        compose.onNodeWithText("No matching transactions").assertDoesNotExist()
        compose.runOnIdle {
            val query = TransactionQuery(limit = 20, dateFrom = BusinessDate(2024, 2, 1),
                dateTo = BusinessDate(2024, 2, 29), kind = TransactionKind.EXPENSE, currency = Currency.SEK)
            assertEquals(listOf(query, query.copy(cursor = "after-grocery")), historyQueries)
        }
        scrollCategoryTo(hasText("Change report filters"))
        compose.onNodeWithText("Change report filters").performClick()
        compose.onNodeWithTag("insights-date-from").assertIsDisplayed()
    }

    @Test fun authorizationLossClearsContributorsAndRetryKeepsTheExactScope() {
        denyNextPage = true
        render(withSpending = true)
        compose.onNodeWithTag("insights-category-groceries").performScrollTo().performClick()
        scrollCategoryTo(hasText("Market purchase"))
        compose.onNodeWithText("Market purchase").assertIsDisplayed()
        scrollCategoryTo(hasText("Load more transactions"))
        compose.onNodeWithText("Load more transactions").performClick()
        scrollCategoryTo(hasText("Try again"))
        compose.onNodeWithText("Market purchase").assertDoesNotExist()
        compose.onNodeWithText("Recorded spending").assertDoesNotExist()
        compose.onNodeWithText("Try again").performClick()
        scrollCategoryTo(hasText("Market purchase"))
        compose.onNodeWithText("Market purchase").assertIsDisplayed()
        compose.runOnIdle {
            val query = TransactionQuery(limit = 20, dateFrom = BusinessDate(2024, 2, 1),
                dateTo = BusinessDate(2024, 2, 29), categoryId = categoryId, kind = TransactionKind.EXPENSE,
                currency = Currency.SEK)
            assertEquals(listOf(query, query.copy(cursor = "after-grocery"), query), historyQueries)
        }
    }

    @Test fun periodOverviewUsesAnExplicitCurrencyAndShowsTextWithCategoryShares() {
        render(withSpending = true)
        compose.onNodeWithText("Currency: SEK").assertIsDisplayed()
        compose.onNodeWithText("+SEK 1,500.00").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("SEK 300.00 · 60%").performScrollTo().assertIsDisplayed()
        compose.onNodeWithTag("insights-share-groceries").assertExists()
        compose.onNodeWithText("Currency: SEK").performScrollTo().performClick()
        compose.onNodeWithText("EUR").performClick()
        compose.onNodeWithText("Currency: EUR").assertIsDisplayed()
        compose.onNodeWithTag("insights-share-groceries").assertDoesNotExist()
        compose.onNodeWithText("No percentage distribution for zero category spending.").assertExists()
    }

    @Test fun currentRecordedBalancesHaveTheirOwnSection() {
        fun account(id: Long, type: AccountType, currency: Currency, current: String) =
            PlanningAccount(AccountId(0, id), "Account $id", type, AccountStatus.ACTIVE, currency,
                current, "800.00", "900.00", "100.00", true)
        render(snapshot = AccountPlanning("2026-10-25T10:00:00Z", BusinessDate(2026, 10, 31), true, listOf(
            account(1, AccountType.NORMAL, Currency.SEK, "3000.00"),
            account(2, AccountType.SAVINGS, Currency.SEK, "1000.00"),
            account(3, AccountType.NORMAL, Currency.EUR, "118.00"),
        ), emptyList()))
        compose.onNodeWithText("2024-02-01 through 2024-02-29").assertExists()
        compose.onNodeWithText("Current recorded balances").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("SEK 4,000.00").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("SEK 1,000.00").assertExists()
        compose.onNodeWithText("Current amounts, not period totals.", substring = true).assertExists()
        compose.onNodeWithText("View accounts").performScrollTo().performClick()
        compose.runOnIdle { assertEquals("Accounts", destination) }
        compose.onNodeWithText("View savings").performScrollTo().performClick()
        compose.runOnIdle { assertEquals("Savings", destination) }
        compose.onNodeWithText("Currency: SEK").performScrollTo().performClick()
        compose.onNodeWithText("EUR").performClick()
        compose.onNodeWithText("EUR 118.00").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("SEK 4,000.00").assertDoesNotExist()
        compose.runOnIdle { assertEquals(1, balanceReads) }
    }

    @Test fun initialReadAndRetryBothUseSubmitAndRetryAfterFailureLoadsData() {
        var attempts = 0
        val report = InsightsReport(range, listOf(
            InsightsCurrencyReport(Currency.SEK, "12.30", "0.00", "12.30", emptyList(), emptyList()),
            InsightsCurrencyReport(Currency.EUR, "0.00", "0.00", "0.00", emptyList(), emptyList()),
            InsightsCurrencyReport(Currency.USD, "0.00", "0.00", "0.00", emptyList(), emptyList()),
        ))
        val session = InsightsSession(InsightsReader {
            attempts++
            if (attempts == 1) RepositoryResult.Failure(ApiFailure.Network) else RepositoryResult.Success(report)
        })
        var submissions = 0
        compose.setContent {
            val scope = rememberCoroutineScope()
            CuenoraTheme { InsightsScreen(session, { action -> submissions++; scope.launch { action() } }, history) { _, _, _ -> } }
        }
        compose.onNodeWithText("Error · Insights unavailable").assertExists()
        assertEquals(1, submissions)
        compose.onNodeWithText("Try again").performClick()
        compose.onNode(hasText("SEK 12.30") and hasAnyAncestor(hasTestTag("insights-income"))).assertExists()
        assertEquals(2, submissions)
        assertEquals(2, attempts)
    }
}

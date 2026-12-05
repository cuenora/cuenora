package org.cuenora.android

import androidx.compose.runtime.*
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.v2.createComposeRule
import kotlinx.coroutines.launch
import org.cuenora.android.ui.*
import org.cuenora.shared.domain.*
import org.cuenora.shared.planning.*
import org.cuenora.shared.recurrence.*
import org.cuenora.shared.repository.Page
import org.cuenora.shared.repository.RepositoryResult
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Rule
import org.junit.Test

class RecurringPaymentNavigationTest {
    @get:Rule val compose = createComposeRule()
    private var navigationCount = 0
    private val cursors = mutableListOf<String?>()
    private val actions = mutableListOf<RecurrenceIntent>()
    private var selectedPayment: OccurrenceReviewTarget? = null
    private val payer = AccountId(0, 7)
    private val occurrence = RecurrenceOccurrence(
        OccurrenceId(0, 3), RuleId(0, 2), BusinessDate(2026, 1, 31),
        BusinessDate(2026, 2, 4), OccurrenceState.PLANNED, Money(1234, Currency.SEK), null, null, "Rent", null,
    )

    private fun renderHome(withRows: Boolean = false) {
        val through = BusinessDate(2026, 11, 30)
        val data = AccountPlanning("2026-11-10T12:00:00Z", through, true, listOf(
            PlanningAccount(payer, "Rent account", AccountType.NORMAL, AccountStatus.ACTIVE, Currency.SEK,
                "500.00", "12.34", "0.00", "487.66", true),
        ), emptyList())
        val rent = occurrence.copy(accountId = payer)
        val subscription = occurrence.copy(id = OccurrenceId(0, 4), dueOn = through,
            accountId = null, amount = Money(2000, Currency.EUR), description = "Subscription")
        val load: suspend (String?) -> RepositoryResult<Page<RecurrenceOccurrence>> = { cursor ->
            cursors += cursor
            RepositoryResult.Success(if (cursor == null) Page(listOf(
                rent, occurrence.copy(id = OccurrenceId(0, 5), state = OccurrenceState.SKIPPED, description = "Already paid"),
            ), "next") else Page(listOf(subscription, subscription.copy(id = OccurrenceId(0, 6),
                dueOn = BusinessDate(2026, 12, 1), description = "Beyond cutoff")), "beyond"))
        }
        val session = PlanningSession(object : PlanningReader {
            override suspend fun load(through: BusinessDate?): RepositoryResult<AccountPlanning> = RepositoryResult.Success(data)
        })
        compose.setContent {
            val scope = rememberCoroutineScope()
            var target by remember { mutableStateOf<OccurrenceReviewTarget?>(null) }
            CuenoraTheme {
                CuenoraApp(homeContent = {
                    if (target == null) {
                        PlanningScreen(session, submit = { action -> scope.launch { action() } },
                            recurrences = { navigationCount++ },
                            upcomingContent = if (withRows) ({ snapshot ->
                                HomeUpcomingPayments(snapshot, load,
                                    review = { target = it; selectedPayment = it },
                                    viewRecurrence = { navigationCount++ })
                            }) else null)
                    } else {
                        RecurrencePanel(RecurrenceScreenState(occurrences = listOf(subscription, rent)),
                            { actions += it }, { target = null }, homeOccurrence = target?.id)
                    }
                })
            }
        }
    }

    @Test fun homeOffersProminentPlannedPaymentReviewRoute() {
        renderHome()

        compose.onNodeWithText("Review planned payments").performScrollTo().assertIsDisplayed().performClick()

        assertEquals(1, navigationCount)
    }

    @Test fun homeShowsIndividualPaymentsAndReviewReturnsWithoutPosting() {
        renderHome(withRows = true)
        compose.onNodeWithText("Review Rent").performScrollTo().assertIsDisplayed().performClick()
        compose.onNodeWithText("Planned · Not confirmed as paid").assertExists()
        compose.onNodeWithText("Not paid yet").performScrollTo().performClick()
        compose.onNodeWithText("Review Rent").assertExists()
        val rentRow = hasTestTag("home-upcoming-${occurrence.id}")
        compose.onNode(hasText("Rent account") and hasAnyAncestor(rentRow)).performScrollTo().assertIsDisplayed()
        compose.runOnIdle {
            assertEquals(OccurrenceReviewTarget(occurrence.id, occurrence.ruleId), selectedPayment)
            assertEquals(emptyList<RecurrenceIntent>(), actions)
        }
    }

    @Test fun homeShowsAccountlessPaymentsAtTheCutoffButNotLaterOrResolvedRows() {
        renderHome(withRows = true)
        compose.onNodeWithText("Load more payments").performScrollTo().performClick()
        compose.onNodeWithText("Review Subscription").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("No account assigned").assertExists()
        compose.onNodeWithText("EUR 20.00").assertExists()
        compose.onNodeWithText("Review Beyond cutoff").assertDoesNotExist()
        compose.onNodeWithText("Review Already paid").assertDoesNotExist()
        compose.onNodeWithText("Load more payments").assertDoesNotExist()
        compose.onNodeWithText("View recurrence").performScrollTo().performClick()
        compose.runOnIdle { assertEquals(listOf(null, "next"), cursors); assertEquals(1, navigationCount) }
    }

    @Test fun backingOutOfHomePaymentDoesNotDispatchAnAction() {
        renderHome(withRows = true)
        compose.onNodeWithText("Review Rent").performScrollTo().performClick()
        compose.onNodeWithContentDescription("Back").performClick()
        compose.onNodeWithText("Review Rent").assertExists()
        compose.runOnIdle { assertEquals(emptyList<RecurrenceIntent>(), actions) }
    }

    @Test fun markingPlannedOccurrencePaidOpensActualTermsWithoutSubmitting() {
        val actions = mutableListOf<RecurrenceIntent>()
        compose.setContent {
            CuenoraTheme {
                RecurrencePanel(
                    RecurrenceScreenState(occurrences = listOf(occurrence)),
                    { actions += it },
                    {},
                )
            }
        }

        compose.onNodeWithText("Review Rent").performScrollTo().performClick()
        compose.onNodeWithText("Record actual payment").performScrollTo().performClick()

        compose.onNodeWithTag("recurrence-actual-amount").assertExists()
        compose.onNodeWithTag("recurrence-actual-date").assertExists()
        compose.onNodeWithText("Review actual terms").assertExists()
        assertEquals(listOf(RecurrenceIntent.Confirm(
            occurrence.id,
            ActualPaymentDraft("12.34", Currency.SEK, "2026-02-04", null, null, "Rent"),
        )), actions)
        assertFalse(actions.contains(RecurrenceIntent.Submit))
    }
}

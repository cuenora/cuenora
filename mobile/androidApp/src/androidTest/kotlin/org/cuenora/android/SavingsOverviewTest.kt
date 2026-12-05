package org.cuenora.android

import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.launch
import org.cuenora.android.ui.*
import org.cuenora.shared.domain.*
import org.cuenora.shared.planning.PlanningReader
import org.cuenora.shared.planning.PlanningSession
import org.cuenora.shared.repository.AccountWithBalance
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.network.ApiFailure
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class SavingsOverviewTest {
    @get:Rule val compose = createComposeRule()

    @Test fun overviewKeepsRecordedTotalsSeparateAndReusesAccountActions() {
        val sek = entry(1, "Rainy day", AccountType.SAVINGS, Currency.SEK, "25.50")
        val eur = entry(2, "Travel", AccountType.SAVINGS, Currency.EUR, "8.00")
        val normal = entry(3, "Everyday", AccountType.NORMAL, Currency.SEK, "900.00")
        var action = ""
        compose.setContent {
            CuenoraTheme {
                SavingsOverviewPanel(
                    state = AccountBrowserState(items = listOf(sek, eur, normal), loaded = true),
                    back = { action = "home" }, retry = {}, more = {},
                    add = { action = "add" }, transfer = { action = "transfer" },
                    open = { action = it.name.value }, receipt = { action = "receipt:${it.name.value}" },
                )
            }
        }
        compose.onNodeWithTag("savings-total-SEK").assertTextContains("SEK 25.50")
        compose.onNodeWithTag("savings-total-EUR").assertTextContains("EUR 8.00")
        compose.onNodeWithText("Everyday", substring = true).assertDoesNotExist()
        click("Add savings account"); assertEquals("add", action)
        click("Rainy day"); assertEquals("Rainy day", action)
        click("Record transfer"); assertEquals("transfer", action)
        click("Record credited interest")
        compose.onNodeWithText("In the form, select the account that actually received the credit.", substring = true).assertExists()
        click("Travel · EUR"); assertEquals("receipt:Travel", action)
        click("Home"); assertEquals("home", action)
    }

    @Test fun homeSavingsEntryDoesNotDependOnPlanningAvailability() {
        val session = PlanningSession(object : PlanningReader {
            override suspend fun load(through: BusinessDate?) = RepositoryResult.Failure(ApiFailure.Network)
        })
        var opened = false
        compose.setContent {
            val scope = rememberCoroutineScope()
            CuenoraTheme {
                PlanningScreen(session, { task -> scope.launch { task() } }, savings = { opened = true })
            }
        }
        click("View savings")
        assertEquals(true, opened)
    }

    @Test fun incompleteAccountPagesNeverLookLikeAnEmptyOrCompleteOverview() {
        val savings = entry(1, "Reserve", AccountType.SAVINGS, Currency.SEK, "25.50")
        var requested = 0
        compose.setContent {
            CuenoraTheme {
                SavingsOverviewPanel(
                    state = AccountBrowserState(items = listOf(savings), nextCursor = "next", loaded = true),
                    back = {}, retry = {}, more = { requested++ }, add = {}, transfer = {}, open = {}, receipt = {},
                )
            }
        }
        compose.onNodeWithText("Partial recorded savings · SEK").assertExists()
        compose.onNodeWithText("Recorded savings · SEK").assertDoesNotExist()
        click("Load more accounts")
        assertEquals(1, requested)
    }

    private fun click(label: String) {
        val node = compose.onNodeWithText(label)
        node.performScrollTo().performClick()
    }

    private fun entry(id: Long, name: String, kind: AccountType, currency: Currency, amount: String) =
        AccountWithBalance(
            Account(AccountId(0, id), OwnerId(0, 1), AccountName(name), kind, currency, AccountStatus.ACTIVE),
            Money(amount.replace(".", "").toLong(), currency),
        )
}

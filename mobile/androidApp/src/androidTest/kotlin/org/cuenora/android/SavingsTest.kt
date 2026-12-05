package org.cuenora.android

import androidx.compose.ui.test.*
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.test.espresso.Espresso.closeSoftKeyboard
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.test.junit4.v2.createComposeRule
import org.cuenora.android.ui.*
import org.cuenora.shared.domain.*
import org.cuenora.shared.repository.*
import org.cuenora.shared.savings.*
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test

class SavingsTest {
    @get:Rule val compose = createComposeRule()
    private val account = Account(AccountId(0, 1), OwnerId(0, 2), AccountName("Savings"), AccountType.SAVINGS, Currency.SEK, AccountStatus.ACTIVE)
    private val actions = mutableListOf<SavingsIntent>()
    private fun render(state: SavingsState) {
        compose.setContent { CuenoraTheme { SavingsPanel(state, { actions += it }, {}) } }
    }
    private fun click(text: String) = compose.onNodeWithText(text).performScrollTo().performClick()

    @Test fun accountDetailSeparatesRecordedBalanceEstimateAndCreditedInterest() {
        var returned = false
        var openedTransfer = false
        val openedScopes = mutableListOf<Boolean>()
        compose.setContent {
            CuenoraTheme {
                SavingsPanel(SavingsState(SavingsStage.Browsing, account), { actions += it }, { returned = true },
                    recordedBalance = Money(100000, Currency.SEK), backLabel = "Savings",
                    recordTransfer = { openedTransfer = true }, viewActivity = { openedScopes += it })
            }
        }
        compose.onNodeWithTag("savings-recorded-balance").assertTextContains("SEK 1000.00")
        compose.onNodeWithText("No estimate available").assertExists()
        compose.onNodeWithText("No interest receipts recorded yet.").assertDoesNotExist()
        click("Record transfer")
        assertTrue(openedTransfer)
        click("View account activity")
        click("View interest credited to this account")
        assertEquals(listOf(false, true), openedScopes)
        click("Record credited interest")
        compose.onNodeWithTag("savings-actual-amount").assertExists()
        assertTrue(actions.isEmpty())
        click("Cancel")
        compose.onNodeWithContentDescription("Back to Savings").performClick()
        assertTrue(returned)
    }

    @Test fun unavailableRecordedBalanceDoesNotLookLikeZero() {
        render(SavingsState(SavingsStage.Browsing, account))
        compose.onNodeWithTag("savings-recorded-balance").assertTextEquals("Recorded balance unavailable")
    }

    @Test fun activityLoadingPreventsLeavingOrStartingAnOverlappingDraft() {
        compose.setContent {
            CuenoraTheme {
                SavingsPanel(SavingsState(SavingsStage.Browsing, account), { actions += it }, {},
                    openingActivity = true)
            }
        }
        compose.onNodeWithContentDescription("Back to Savings").assertIsNotEnabled()
        compose.onNodeWithText("Record credited interest").assertDoesNotExist()
        compose.onNodeWithText("Opening account activity…").assertExists()
    }

    @Test fun receiptFormFollowsPenAndSelectsReceivingAccountIndependently() {
        val receiving = account.copy(id = AccountId(0, 3), name = AccountName("Everyday"),
            type = AccountType.NORMAL, currency = Currency.EUR)
        render(SavingsState(SavingsStage.Browsing, account, receivingAccounts = listOf(account, receiving)))
        click("Record credited interest")
        compose.onNodeWithText("Record credited interest").assertIsDisplayed()
        val fields = listOf("savings-receipt-origin", "savings-actual-amount", "savings-actual-date", "savings-receiver-picker")
        fields.map { compose.onNodeWithTag(it).getUnclippedBoundsInRoot() }.zipWithNext().forEach { (first, next) ->
            assertTrue(first.bottom <= next.top)
        }
        compose.onNodeWithTag("savings-receiver-picker").assertTextContains("Choose a receiving account")
        click("Review actual receipt")
        assertTrue(actions.isEmpty())
        compose.onNodeWithTag("savings-receiver-picker").performScrollTo().performClick()
        compose.onNodeWithText("Everyday · EUR").performClick()
        compose.onNodeWithTag("savings-actual-amount").performScrollTo().performTextReplacement("4,00")
        closeSoftKeyboard()
        compose.selectNativeDate("savings-actual-date", 2026, 11, 10)
        click("Review actual receipt")
        assertEquals(SavingsIntent.Review(SavingsAction.Receipt(receiving.id, "4.00", Currency.EUR, "2026-11-10")), actions.single())
    }

    @Test fun cancellingReceiptDiscardsOnlyReceiptDraft() {
        render(SavingsState(SavingsStage.Browsing, account, receivingAccounts = listOf(account)))
        click("Forecast")
        compose.selectNativeDate("savings-start", 2026, 12, 6)
        click("Actual receipt")
        compose.selectNativeDate("savings-actual-date", 2026, 11, 10)
        click("Cancel")
        compose.onNodeWithText("Discard changes?").assertExists()
        compose.onNodeWithText("Keep editing").performClick()
        compose.onNodeWithTag("savings-actual-date").assertTextContains("2026-11-10")
        click("Cancel")
        compose.onNodeWithText("Discard", useUnmergedTree = true).performClick()
        click("Forecast")
        compose.onNodeWithTag("savings-start").assertTextContains("2026-12-06")
        click("Actual receipt")
        compose.onNodeWithTag("savings-actual-date").assert(
            SemanticsMatcher.expectValue(SemanticsProperties.EditableText, AnnotatedString("")))
        assertTrue(actions.isEmpty())
    }

    @Test fun receiptEntryOpensActualFieldsWithoutSelectingAReceivingAccountOrWriting() {
        compose.setContent {
            CuenoraTheme {
                SavingsPanel(SavingsState(SavingsStage.Browsing, account, receivingAccounts = listOf(account)),
                    { actions += it }, {}, startReceipt = true)
            }
        }
        compose.onNodeWithTag("savings-actual-amount").assertExists()
        compose.onNodeWithTag("savings-receiver-picker").assertTextContains("Choose a receiving account")
        assertTrue(actions.isEmpty())
    }

    @Test fun datesStartEmptyAndForecastRequiresExplicitAction() {
        render(SavingsState(SavingsStage.Browsing, account, receivingAccounts = listOf(account)))
        click("Forecast")
        compose.onNodeWithTag("savings-start").assert(SemanticsMatcher.expectValue(SemanticsProperties.EditableText, AnnotatedString("")))
        compose.onNodeWithTag("savings-end").assert(SemanticsMatcher.expectValue(SemanticsProperties.EditableText, AnnotatedString("")))
        assertTrue(actions.isEmpty())
        compose.selectNativeDate("savings-start", 2099, 1, 1)
        compose.selectNativeDate("savings-end", 2099, 1, 31)
        click("Calculate estimate")
        assertEquals(listOf(SavingsIntent.Forecast("2099-01-01", "2099-01-31")), actions)
    }
    @Test fun actualReceiptReviewShowsOnlyReceivingAccountEffectAndNeedsConfirmation() {
        render(SavingsState(SavingsStage.Review, account, action = SavingsAction.Receipt(AccountId(0, 3), "4.00", Currency.SEK, "2026-11-10")))
        compose.onNodeWithText("Actual credited interest: 4.00 SEK").assertExists()
        compose.onNodeWithText("Only the receiving account is credited. No second credit is added to savings.").assertExists()
        assertTrue(actions.isEmpty())
        click("Confirm interest receipt")
        assertEquals(listOf(SavingsIntent.Confirm), actions)
    }
    @Test fun receiptReviewPreviewsOnlyTheReceivingBalanceAndRequiresExplicitConfirmation() {
        val receiving = account.copy(id = AccountId(0, 3), name = AccountName("Everyday"),
            type = AccountType.NORMAL, currency = Currency.EUR)
        val receipt = SavingsAction.Receipt(receiving.id, "4", Currency.EUR, "2026-11-10")
        compose.setContent {
            CuenoraTheme {
                SavingsPanel(SavingsState(SavingsStage.Review, account, receivingAccounts = listOf(receiving), action = receipt),
                    { actions += it }, {}, recordedBalance = Money(100000, Currency.SEK),
                    receiptBalances = listOf(AccountWithBalance(receiving, Money(250000, Currency.EUR))))
            }
        }
        compose.onNodeWithText("Review the recorded effect").assertExists()
        compose.onNodeWithText("Receiving account: Everyday").assertExists()
        compose.onNodeWithText("EUR 2500.00").assertExists()
        compose.onNodeWithText("EUR 2504.00").assertExists()
        compose.onNodeWithText("Savings unchanged").assertExists()
        compose.onNodeWithText("SEK 1000.00").assertExists()
        compose.onNodeWithText("Interest income").assertExists()
        compose.onNodeWithText("EUR 4.00").assertExists()
        assertTrue(actions.isEmpty())
        click("Confirm interest receipt")
        assertEquals(listOf(SavingsIntent.Confirm), actions)
    }

    @Test fun receiptReviewRejectsMismatchedBalanceAndRecoveryNeverProjectsAnotherCredit() {
        val receiving = account.copy(id = AccountId(0, 3), name = AccountName("Everyday"), type = AccountType.NORMAL)
        val receipt = SavingsAction.Receipt(receiving.id, "4.00", Currency.SEK, "2026-11-10")
        val reviewing = SavingsState(SavingsStage.Review, account, receivingAccounts = listOf(receiving), action = receipt)
        var state by mutableStateOf(reviewing)
        var snapshots by mutableStateOf(listOf(AccountWithBalance(receiving.copy(ownerId = OwnerId(0, 9)), Money(250000, Currency.SEK))))
        compose.setContent {
            CuenoraTheme { SavingsPanel(state, { actions += it }, {}, receiptBalances = snapshots) }
        }
        compose.onNodeWithText("A receiving-account balance estimate is unavailable.").assertExists()
        compose.onNodeWithText("SEK 2500.00").assertDoesNotExist()
        compose.onNodeWithText("SEK 2504.00").assertDoesNotExist()
        compose.runOnIdle { snapshots = listOf(AccountWithBalance(receiving, Money(Long.MAX_VALUE, Currency.SEK))) }
        compose.onNodeWithText("SEK 92233720368547758.07").assertExists()
        compose.onNodeWithText("Estimated balance after recording").assertDoesNotExist()
        compose.runOnIdle {
            snapshots = listOf(AccountWithBalance(receiving, Money(250000, Currency.SEK)))
            state = reviewing.copy(stage = SavingsStage.Uncertain)
        }
        compose.onNodeWithText("Review the recorded effect").assertDoesNotExist()
        compose.onNodeWithText("SEK 2504.00").assertDoesNotExist()
        compose.onNodeWithText("Confirm interest receipt").assertDoesNotExist()
        assertTrue(actions.isEmpty())
        click("Retry original request")
        assertEquals(listOf(SavingsIntent.Confirm), actions)
    }

    @Test fun uncertainWriteOffersOriginalRetryAndNoNewForms() {
        render(SavingsState(SavingsStage.Uncertain, account, action = SavingsAction.Rate(account.id,
            SavingsRateCommand(BusinessDate(2026, 11, 10), "3.00"))))
        compose.onNodeWithText("Add rate version").assertDoesNotExist()
        click("Retry original request")
        assertEquals(listOf(SavingsIntent.Confirm), actions)
    }
    @Test fun interestTermsFollowsPenHierarchyAndDisclosesHistoryOnDemand() {
        val rate = SavingsRateVersion("rate-v1", SavingsRateCommand(BusinessDate(2026, 11, 1), "3.00"))
        render(SavingsState(SavingsStage.Browsing, account, rates = listOf(rate), ratesCursor = "2026-11-01"))
        click("Configure interest")
        compose.onNodeWithText("Interest terms").assertIsDisplayed()
        compose.onNodeWithText("Nominal annual rate").assertExists()
        val fields = listOf("savings-rate", "savings-effective", "savings-payout-frequency")
        fields.map { compose.onNodeWithTag(it).getUnclippedBoundsInRoot() }.zipWithNext().forEach { (first, next) ->
            assertTrue(first.bottom <= next.top)
        }
        compose.onNodeWithText("2026-11-01 · 3.00% nominal annual").assertDoesNotExist()
        click("View rate history")
        compose.onNodeWithText("2026-11-01 · 3.00% nominal annual").performScrollTo().assertIsDisplayed()
        assertTrue(actions.isEmpty())
        click("Load more rates")
        assertEquals(listOf(SavingsIntent.MoreRates), actions)
    }

    @Test fun cancellingInterestTermsDiscardsOnlyThatDraftAndReturnsToAccount() {
        render(SavingsState(SavingsStage.Browsing, account))
        click("Forecast")
        compose.selectNativeDate("savings-start", 2026, 12, 6)
        click("Terms and rates")
        compose.selectNativeDate("savings-effective", 2026, 11, 1)
        click("Cancel")
        compose.onNodeWithText("Discard changes?").assertExists()
        compose.onNodeWithText("Keep editing").performClick()
        compose.onNodeWithTag("savings-effective").assertTextContains("2026-11-01")
        click("Cancel")
        compose.onNodeWithText("Discard", useUnmergedTree = true).performClick()
        compose.onNodeWithText("Configure interest").performScrollTo().assertIsDisplayed()
        assertTrue(actions.isEmpty())
        click("Forecast")
        compose.onNodeWithTag("savings-start").assertTextContains("2026-12-06")
        click("Terms and rates")
        compose.onNodeWithTag("savings-effective").assert(
            SemanticsMatcher.expectValue(SemanticsProperties.EditableText, AnnotatedString("")))
    }

    @Test fun confirmedTermsDoNotClearAnUnconfirmedRate() = assertIndependentDraftAfterSave(termsFirst = true)

    @Test fun confirmedRateDoesNotClearUnconfirmedTerms() = assertIndependentDraftAfterSave(termsFirst = false)

    private fun assertIndependentDraftAfterSave(termsFirst: Boolean) {
        var state by mutableStateOf(SavingsState(SavingsStage.Browsing, account))
        compose.setContent {
            CuenoraTheme {
                SavingsPanel(state, { intent ->
                    actions += intent
                    state = when (intent) {
                        is SavingsIntent.Review -> state.copy(stage = SavingsStage.Review, action = intent.action)
                        SavingsIntent.Confirm -> state.copy(stage = SavingsStage.Saved)
                        SavingsIntent.Refresh -> state.copy(stage = SavingsStage.Browsing, action = null)
                        else -> state
                    }
                }, {})
            }
        }
        click("Forecast")
        compose.selectNativeDate("savings-start", 2026, 12, 6)
        click("Terms and rates")
        compose.selectNativeDate("savings-effective", 2026, 11, 1)
        click("Choose payout frequency")
        compose.onNodeWithText("Monthly").performClick()
        click("Exclude projected payouts")
        compose.onNodeWithTag("savings-rate").performScrollTo().performTextReplacement("3.25")
        closeSoftKeyboard()
        click(if (termsFirst) "Review terms" else "Review rate")
        click("Apply configuration version")
        click("Reload savings")
        click("Cancel")
        compose.onNodeWithText("Discard changes?").assertExists()
        compose.onNodeWithText("Keep editing").performClick()
        if (termsFirst) compose.onNodeWithTag("savings-rate").assertTextContains("3.25")
        else compose.onNodeWithTag("savings-payout-frequency").assertTextContains("Monthly")
        compose.onNodeWithTag("savings-effective").assertTextContains("2026-11-01")
        click("Cancel")
        compose.onNodeWithText("Discard", useUnmergedTree = true).performClick()
        compose.onNodeWithContentDescription("Back to Savings").performClick()
        compose.onNodeWithText("Discard changes?").assertExists()
        compose.onNodeWithText("Keep editing").performClick()
        click("Forecast")
        compose.onNodeWithTag("savings-start").assertTextContains("2026-12-06")
        val reviewed = actions.filterIsInstance<SavingsIntent.Review>().single().action
        assertTrue(if (termsFirst) reviewed is SavingsAction.Terms else reviewed is SavingsAction.Rate)
        assertEquals(1, actions.count { it == SavingsIntent.Confirm })
    }

    @Test fun termsRequireExplicitCapitalizationChoice() {
        render(SavingsState(SavingsStage.Browsing, account))
        click("Configure interest")
        compose.selectNativeDate("savings-effective", 2026, 11, 10)
        click("Choose payout frequency")
        compose.onNodeWithText("Monthly").performClick()
        click("Review terms")
        assertTrue(actions.isEmpty())
        click("Exclude projected payouts")
        click("Review terms")
        assertEquals(SavingsIntent.Review(SavingsAction.Terms(account.id, SavingsTermsCommand(BusinessDate(2026, 11, 10), "monthly", false))), actions.single())
    }
    @Test fun commaRateIsCanonicalBeforeReviewIntent() {
        render(SavingsState(SavingsStage.Browsing, account))
        click("Configure interest")
        compose.selectNativeDate("savings-effective", 2026, 11, 10)
        compose.onNodeWithTag("savings-rate").performScrollTo().performTextReplacement("3,125")
        closeSoftKeyboard()
        click("Review rate")
        assertEquals(SavingsIntent.Review(SavingsAction.Rate(account.id,
            SavingsRateCommand(BusinessDate(2026, 11, 10), "3.125"))), actions.single())
    }
    @Test fun commaCreditedAmountIsCanonicalBeforeReceiptReview() {
        render(SavingsState(SavingsStage.Browsing, account, receivingAccounts = listOf(account)))
        click("Record credited interest")
        compose.onNodeWithTag("savings-receiver-picker").performScrollTo().performClick()
        compose.onNode(hasText("Savings · SEK") and hasClickAction()).performClick()
        compose.onNodeWithTag("savings-actual-amount").performScrollTo().performTextReplacement("1,25")
        closeSoftKeyboard()
        compose.selectNativeDate("savings-actual-date", 2026, 11, 10)
        click("Review actual receipt")
        assertEquals(SavingsIntent.Review(SavingsAction.Receipt(account.id, "1.25", Currency.SEK,
            "2026-11-10", null)), actions.single())
    }
    @Test fun arbitraryPrecisionProjectionIsLabeledAndNotAnActualReceipt() {
        val estimate = SavingsEstimate(account.id, Currency.SEK, BusinessDate(2099, 1, 1), BusinessDate(2099, 1, 31), BusinessDate(2026, 11, 10),
            Money(100000, Currency.SEK), "constant_posted_snapshot", false, true,
            SavingsTermsCommand(BusinessDate(2099, 1, 1), "monthly", false), emptyList(),
            listOf(SavingsEstimatePeriod(BusinessDate(2099, 1, 1), BusinessDate(2099, 1, 31), ExactAccrual("999999999999999999999", "7"), "99999999999999999999.00")))
        render(SavingsState(SavingsStage.Browsing, account, estimate = estimate))
        click("Forecast")
        compose.onNodeWithText("Estimate only — no balance or realized income changes.").performScrollTo().assertExists()
        compose.onNodeWithText("Projected payout: 99999999999999999999.00 SEK").performScrollTo().assertExists()
        compose.onNodeWithText("Confirm interest receipt").assertDoesNotExist()
    }
}

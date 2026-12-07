package org.cuenora.android

import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import org.cuenora.android.ui.AuthenticationRootWithContent
import org.cuenora.android.ui.OnboardingRoot
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.remember
import androidx.compose.runtime.DisposableEffect
import org.cuenora.android.ui.AccountBrowser
import org.cuenora.android.ui.AccountsScreen
import org.cuenora.android.ui.CuenoraTheme
import org.cuenora.android.ui.StartupSplashController
import org.cuenora.android.ui.StartupSplashReadiness
import org.cuenora.shared.auth.AuthPhase
import org.cuenora.shared.domain.AccountType
import org.cuenora.android.ui.AccountCreationHost
import org.cuenora.android.ui.SavingsOverviewScreen
import org.cuenora.android.ui.HomeFirstUse
import org.cuenora.shared.onboarding.OnboardingStage
import org.cuenora.android.ui.Destination
import org.cuenora.android.ui.DestinationRequest
import org.cuenora.android.ui.LocalDestinationRequest
import org.cuenora.shared.domain.TransactionKind

class MainActivity : ComponentActivity() {
    private lateinit var startupSplash: StartupSplashController

    override fun onCreate(savedInstanceState: Bundle?) {
        startupSplash = StartupSplashController()
        runCatching {
            installSplashScreen().apply {
                setKeepOnScreenCondition(startupSplash::shouldKeepOnScreen)
                setOnExitAnimationListener { provider ->
                    val scale = runCatching {
                        Settings.Global.getFloat(contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
                    }.getOrDefault(1f)
                    startupSplash.onExit(provider, scale, System.currentTimeMillis())
                }
            }
        }.onFailure {
            startupSplash.markReady()
        }
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        val authentication = (application as CuenoraApplication).authentication
        lifecycleScope.launch {
            repeatOnLifecycle(Lifecycle.State.STARTED) {
                while (true) {
                    authentication.submit {
                        authentication.session.restore()
                        authentication.session.renewIfNeeded()
                    }
                    delay(1_000)
                }
            }
        }
        enableEdgeToEdge()
        setContent {
            val authState = authentication.session.state.collectAsState().value
            val initialHomeReady = remember { mutableStateOf(false) }
            SideEffect {
                if (StartupSplashReadiness.isReady(authState.phase, null, busy = false)) {
                    startupSplash.markReady()
                } else if ((authState.phase == AuthPhase.SignedIn || authState.phase == AuthPhase.Renewing) && initialHomeReady.value) {
                    startupSplash.markReady()
                }
            }
            CuenoraTheme {
                AuthenticationRootWithContent(authentication.session, authentication::execute) {
                    val onboarding = remember { authentication.newOnboarding() }
                    DisposableEffect(onboarding) { onDispose { onboarding.clear() } }
                    val accounts = remember { AccountBrowser(authentication.newAccountReader()) }
                    val accountArchive = remember { authentication.newAccountArchive() }
                    DisposableEffect(accountArchive) { onDispose { accountArchive.clear() } }
                    val expenseEdit = remember { authentication.newExpenseEdit() }
                    DisposableEffect(expenseEdit) { onDispose { expenseEdit.clear() } }
                    val transactionVoid = remember { authentication.newTransactionVoid() }
                    DisposableEffect(transactionVoid) { onDispose { transactionVoid.clear() } }
                    val history = remember { org.cuenora.android.ui.TransactionBrowser(authentication.newHistoryReader()) }
                    DisposableEffect(history) { onDispose { history.clear() } }
                    val firstUseHistory = remember { authentication.newHistoryReader() }
                    val homeRevision = remember { mutableIntStateOf(0) }
                    val addFromHome = remember { mutableStateOf(false) }
                    val recordFromHome = remember { mutableStateOf(false) }
                    val planningReader = remember { authentication.newPlanningReader() }
                    val planning = remember { org.cuenora.shared.planning.PlanningSession(planningReader) }
                    val insights = remember { authentication.newInsights() }
                    val categoryHistory = remember { authentication.newHistoryReader() }
                    val presentationActive = remember { mutableStateOf(true) }
                    DisposableEffect(planning, insights) {
                        onDispose {
                            presentationActive.value = false
                            planningReader.clear()
                            planning.clear()
                            insights.clear()
                        }
                    }
                    suspend fun refreshFinancialViews() {
                        homeRevision.intValue++
                        accounts.refresh()
                        history.refresh()
                        planning.refresh()
                        if (insights.state.value.loaded) insights.refresh()
                    }
                    val recording = remember { authentication.newRecording() }
                    DisposableEffect(recording) { onDispose { recording.clear() } }
                    DisposableEffect(accounts) { onDispose { accounts.clear() } }
                    val savings = remember { authentication.newSavings() }
                    DisposableEffect(savings) { onDispose { savings.clear() } }
                    val savingsState = savings.state.collectAsState().value
                    val savingsAccount = savingsState.account
                    val loadedAccounts = accounts.state.collectAsState().value.items
                    val recordedSavingsBalance = loadedAccounts.firstOrNull {
                        it.account.id == savingsAccount?.id && it.account.ownerId == savingsAccount.ownerId
                    }?.balance
                    val destinationRequest = remember { mutableStateOf<DestinationRequest?>(null) }
                    val openingSavingsActivity = remember { mutableStateOf(false) }
                    val savingsActivityUnavailable = remember(savingsAccount?.id) { mutableStateOf(false) }
                    val showSavingsOverview = remember { mutableStateOf(false) }
                    val startSavingsReceipt = remember { mutableStateOf(false) }
                    val recurrence = remember { authentication.newRecurrence() }
                    val showRecurrence = remember { mutableStateOf(false) }
                    val homePaymentReview = remember { mutableStateOf<org.cuenora.shared.recurrence.OccurrenceReviewTarget?>(null) }
                    DisposableEffect(recurrence) { onDispose { recurrence.clear() } }
                    val recordingState = recording.state.collectAsState().value
                    val onboardingState = onboarding.state.collectAsState().value
                    SideEffect {
                        if (StartupSplashReadiness.isReady(authState.phase, onboardingState.stage, onboardingState.busy)) {
                            initialHomeReady.value = true
                            startupSplash.markReady()
                        }
                    }
                    androidx.compose.foundation.layout.Box {
                        AccountCreationHost(onboarding, authentication::execute,
                            finished = {
                                addFromHome.value = false
                                authentication.execute { onboarding.load(); refreshFinancialViews() }
                            },
                            backLabel = when {
                                addFromHome.value -> "Home"
                                showSavingsOverview.value -> "Savings"
                                else -> "Accounts"
                            }) { create, enabled ->
                            val add: () -> Unit = { create(AccountType.NORMAL) }
                            if (showSavingsOverview.value) {
                                SavingsOverviewScreen(accounts, authentication::execute,
                                    back = { showSavingsOverview.value = false },
                                    add = if (enabled) ({ create(AccountType.SAVINGS) }) else null,
                                    transfer = { authentication.execute { recording.beginTransfer() } },
                                    open = { account ->
                                        startSavingsReceipt.value = false
                                        authentication.execute { savings.open(account) }
                                    },
                                    receipt = { account ->
                                        startSavingsReceipt.value = true
                                        authentication.execute { savings.open(account) }
                                    })
                            } else CompositionLocalProvider(LocalDestinationRequest provides destinationRequest.value) {
                                OnboardingRoot(onboarding, accountsContent = {
                                    AccountsScreen(accounts, addAccount = add, addAccountEnabled = enabled,
                                        updateAccountStatus = accountArchive::update, refreshAccountViews = { refreshFinancialViews() }, savingsActivity = { account ->
                                        startSavingsReceipt.value = false
                                        authentication.execute { savings.open(account) }
                                    }, submit = authentication::execute, recordActivity = { account ->
                                        authentication.execute { recording.begin(account) }
                                    })
                                }, submit = authentication::execute, transactionsContent = {
                                    org.cuenora.android.ui.TransactionsScreen(history, authentication::execute, transactionVoid,
                                        onVoided = { authentication.execute { refreshFinancialViews() } },
                                        expenseEdit = expenseEdit, onEdited = { authentication.execute { refreshFinancialViews() } }) {
                                        authentication.execute { recording.begin() }
                                    }
                                }, recordActivity = { authentication.execute { recording.begin() } },
                                    recurrenceActivity = { showRecurrence.value = true },
                                    addAccount = add, addAccountEnabled = enabled,
                                    homeContent = {
                                        val navigate = org.cuenora.android.ui.LocalDestinationNavigation.current
                                        HomeFirstUse(
                                            eligible = onboardingState.stage == OnboardingStage.Empty,
                                            history = firstUseHistory,
                                            revision = homeRevision.intValue,
                                            submit = authentication::execute,
                                            addAccount = { addFromHome.value = true; add() },
                                            addEnabled = enabled,
                                            recordIncome = {
                                                recordFromHome.value = true
                                                authentication.execute { recording.beginIncome() }
                                            },
                                            recordExpense = {
                                                recordFromHome.value = true
                                                authentication.execute { recording.begin() }
                                            },
                                            viewTransactions = { navigate(Destination.Transactions) },
                                            viewRecurrence = { showRecurrence.value = true },
                                        ) {
                                            org.cuenora.android.ui.PlanningScreen(planning, authentication::execute,
                                                accounts = { navigate(org.cuenora.android.ui.Destination.Accounts) },
                                                recurrences = { showRecurrence.value = true },
                                                upcomingContent = { snapshot ->
                                                    org.cuenora.android.ui.HomeUpcomingPayments(
                                                        snapshot, planningReader::upcomingPayments,
                                                        review = { homePaymentReview.value = it },
                                                        viewRecurrence = { showRecurrence.value = true },
                                                    )
                                                },
                                                profileTimeZone = onboardingState.profile?.timeZone,
                                                savings = { showSavingsOverview.value = true })
                                        }
                                    }, insightsContent = {
                                        val navigate = org.cuenora.android.ui.LocalDestinationNavigation.current
                                        org.cuenora.android.ui.InsightsScreen(
                                            insights, authentication::execute, categoryHistory, planning = planning,
                                            onAccounts = { navigate(org.cuenora.android.ui.Destination.Accounts) },
                                            onSavings = { showSavingsOverview.value = true },
                                        ) { from, to, category ->
                                            authentication.execute {
                                                if (!presentationActive.value || history.state.value.busy) return@execute
                                                history.openFilters()
                                                history.updateDraft(org.cuenora.android.ui.HistoryFilterDraft(from = from, to = to, category = category))
                                                history.applyFilters()
                                                if (presentationActive.value) navigate(org.cuenora.android.ui.Destination.Transactions)
                                            }
                                        }
                                    })
                            }
                        }
                        if (savingsState.stage != org.cuenora.shared.savings.SavingsStage.Closed) {
                            org.cuenora.android.ui.SavingsScreen(savings, authentication::execute,
                                changed = { authentication.execute { refreshFinancialViews() } },
                                done = { savings.close() }, startReceipt = startSavingsReceipt.value,
                                recordedBalance = recordedSavingsBalance,
                                receiptBalances = loadedAccounts,
                                backLabel = if (showSavingsOverview.value) "Savings" else "Accounts",
                                recordTransfer = { authentication.execute { recording.beginTransfer() } },
                                openingActivity = openingSavingsActivity.value,
                                activityUnavailable = savingsActivityUnavailable.value,
                                viewActivity = { creditedOnly ->
                                    if (savingsAccount != null && !openingSavingsActivity.value && !savings.state.value.busy) {
                                        openingSavingsActivity.value = true
                                        savingsActivityUnavailable.value = false
                                        authentication.execute {
                                            try {
                                                if (!presentationActive.value ||
                                                    savings.state.value.account?.id != savingsAccount.id) return@execute
                                                val linked = history.openLinkedActivity(savingsAccount.id,
                                                    kind = if (creditedOnly) TransactionKind.INTEREST_INCOME else null)
                                                if (presentationActive.value && !linked) {
                                                    savingsActivityUnavailable.value = true
                                                } else if (presentationActive.value) {
                                                    savings.close()
                                                    showSavingsOverview.value = false
                                                    destinationRequest.value = DestinationRequest(Destination.Transactions) {
                                                        destinationRequest.value = null
                                                    }
                                                }
                                            } finally {
                                                openingSavingsActivity.value = false
                                            }
                                        }
                                    }
                                })
                        }
                        val paymentTarget = homePaymentReview.value
                        if (paymentTarget != null) {
                            val review = remember(paymentTarget) { authentication.newOccurrenceReview(paymentTarget) }
                            DisposableEffect(review) { onDispose { review.clear() } }
                            org.cuenora.android.ui.RecurrenceScreen(review, authentication::execute,
                                changed = { authentication.execute { refreshFinancialViews() } },
                                done = { homePaymentReview.value = null }, homeOccurrence = paymentTarget.id)
                        } else if (showRecurrence.value) {
                            org.cuenora.android.ui.RecurrenceScreen(recurrence, authentication::execute,
                                changed = { authentication.execute { refreshFinancialViews() } },
                                done = { showRecurrence.value = false })
                        }
                        if (recordingState.stage != org.cuenora.shared.recording.RecordingStage.Closed) {
                            org.cuenora.android.ui.RecordingScreen(recording, authentication::execute,
                                backLabel = when {
                                    recordFromHome.value -> "Home"
                                    showSavingsOverview.value || savingsAccount != null -> "Savings"
                                    else -> "Transactions"
                                }) {
                                recordFromHome.value = false
                                recording.cancel()
                                authentication.execute { refreshFinancialViews() }
                            }
                        }
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        if (::startupSplash.isInitialized) startupSplash.close()
        super.onDestroy()
    }
}

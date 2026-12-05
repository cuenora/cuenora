package org.cuenora.android.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonPrimitive
import org.cuenora.shared.domain.*
import org.cuenora.shared.repository.*
import org.cuenora.shared.savings.*
import org.cuenora.shared.serialization.MoneyAmountSerializer

sealed interface SavingsIntent {
    data class Review(val action: SavingsAction) : SavingsIntent
    data class Forecast(val start: String, val end: String) : SavingsIntent
    data object Confirm : SavingsIntent
    data object Edit : SavingsIntent
    data object Refresh : SavingsIntent
    data object MoreTerms : SavingsIntent
    data object MoreRates : SavingsIntent
}

@Composable
fun SavingsScreen(flow: SavingsSession, submit: (suspend () -> Unit) -> Unit, changed: () -> Unit, done: () -> Unit,
                  startReceipt: Boolean = false, recordedBalance: Money? = null,
                  backLabel: String = "Accounts", recordTransfer: (() -> Unit)? = null,
                  viewActivity: ((Boolean) -> Unit)? = null, openingActivity: Boolean = false,
                  activityUnavailable: Boolean = false,
                  receiptBalances: List<AccountWithBalance> = emptyList()) {
    val state by flow.state.collectAsState()
    LaunchedEffect(state.stage) { if (state.stage == SavingsStage.Saved) changed() }
    SavingsPanel(state, { intent ->
        when (intent) {
            is SavingsIntent.Review -> flow.review(intent.action)
            is SavingsIntent.Forecast -> submit { flow.forecast(intent.start, intent.end) }
            SavingsIntent.Confirm -> submit { flow.confirm() }
            SavingsIntent.Edit -> flow.edit()
            SavingsIntent.Refresh -> state.account?.let { account -> submit { flow.open(account) } }
            SavingsIntent.MoreTerms -> submit { flow.moreTerms() }
            SavingsIntent.MoreRates -> submit { flow.moreRates() }
        }
    }, done, startReceipt, recordedBalance, backLabel, recordTransfer, viewActivity, openingActivity, activityUnavailable, receiptBalances)
}

/** Memory-only drafts; estimates can never be converted into a receipt by an automatic action. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SavingsPanel(
    state: SavingsState, act: (SavingsIntent) -> Unit, done: () -> Unit, startReceipt: Boolean = false,
    recordedBalance: Money? = null, backLabel: String = "Savings",
    recordTransfer: (() -> Unit)? = null, viewActivity: ((Boolean) -> Unit)? = null, openingActivity: Boolean = false,
    activityUnavailable: Boolean = false,
    receiptBalances: List<AccountWithBalance> = emptyList(),
) {
    var tab by remember(startReceipt) { mutableStateOf(if (startReceipt) "Actual receipt" else "Overview") }
    val overviewScroll = rememberScrollState()
    val formScroll = key(tab) { rememberScrollState() }
    var discarding by remember { mutableStateOf<SavingsDiscard?>(null) }
    var dirty by remember { mutableStateOf(false) }
    val draft = remember { SavingsDraft() }
    LaunchedEffect(state.stage) {
        if (state.stage == SavingsStage.Saved) {
            if (state.action is SavingsAction.Receipt) draft.clearReceipt()
            draft.confirmedInterestVersion(state.action)
        }
    }
    val isTermsForm = state.stage == SavingsStage.Browsing && tab == "Terms and rates" && !openingActivity
    val isReceiptForm = state.stage == SavingsStage.Browsing && tab == "Actual receipt" && !openingActivity
    val isReceiptReview = state.stage == SavingsStage.Review && state.action is SavingsAction.Receipt
    val canGoBack = !state.busy && !openingActivity
    val closeTerms = {
        draft.clearTerms()
        tab = "Overview"
    }
    val closeReceipt = {
        if (isReceiptReview) act(SavingsIntent.Edit)
        draft.clearReceipt()
        if (startReceipt) done() else tab = "Overview"
    }
    val back = {
        if (canGoBack) {
            when {
                isTermsForm && draft.hasUnsavedInterest -> discarding = SavingsDiscard.Terms
                isTermsForm -> closeTerms()
                isReceiptReview || isReceiptForm && draft.receiptEdited -> discarding = SavingsDiscard.Receipt
                isReceiptForm -> closeReceipt()
                dirty || draft.receiptEdited || draft.hasUnsavedInterest || state.stage == SavingsStage.Review ->
                    discarding = SavingsDiscard.Screen
                else -> done()
            }
        }
    }
    BackHandler { back() }
    discarding?.let { target ->
        CuenoraDiscardDialog(onKeepEditing = { discarding = null }, onDiscard = {
            discarding = null
            when (target) {
                SavingsDiscard.Screen -> done()
                SavingsDiscard.Terms -> closeTerms()
                SavingsDiscard.Receipt -> closeReceipt()
            }
        })
    }
    Scaffold(Modifier.fillMaxSize().testTag("savings-screen"), contentWindowInsets = WindowInsets.safeDrawing,
        topBar = {
            val detail = state.stage == SavingsStage.Browsing && tab == "Overview"
            val usesLabeledBack = detail || isTermsForm || isReceiptForm || isReceiptReview
            val parent = when {
                isTermsForm -> state.account?.name?.value ?: "Savings"
                isReceiptForm || isReceiptReview -> if (startReceipt) "Savings" else state.account?.name?.value ?: "Savings"
                else -> backLabel
            }
            TopAppBar(title = { if (!usesLabeledBack) Text("Savings") }, navigationIcon = {
                if (usesLabeledBack) {
                    TextButton(onClick = back, enabled = canGoBack,
                        modifier = Modifier.padding(start = 16.dp).cuenoraFocus()
                            .semantics { contentDescription = "Back to $parent" }) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = null, modifier = Modifier.size(20.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(parent)
                    }
                } else {
                    IconButton(onClick = back, enabled = canGoBack) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back")
                    }
                }
            }, colors = TopAppBarDefaults.topAppBarColors(containerColor = MaterialTheme.colorScheme.background))
        }) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding).imePadding()
            .verticalScroll(if (state.stage == SavingsStage.Browsing && tab == "Overview") overviewScroll else formScroll).padding(24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            if (!isTermsForm && !isReceiptForm && !isReceiptReview) Text(state.account?.name?.value ?: "Savings", style = MaterialTheme.typography.headlineMedium,
                modifier = Modifier.semantics { heading() })
            when (state.stage) {
                SavingsStage.Loading -> CuenoraLoading("Reading savings and checking secure recovery…")
                SavingsStage.Browsing -> if (openingActivity) {
                    CuenoraLoading("Opening account activity…")
                } else {
                    if (tab != "Overview" && !isTermsForm && !isReceiptForm) {
                        // Existing forms remain directly reachable without crowding the account detail.
                        listOf("Overview", "Terms and rates", "Forecast", "Actual receipt").forEach { label ->
                            FilterChip(selected = tab == label, onClick = { tab = label }, label = { Text(label) })
                        }
                        TextButton(onClick = { dirty = false; act(SavingsIntent.Refresh) }, enabled = !state.busy) {
                            Text("Refresh savings")
                        }
                    }
                    when (tab) {
                        "Terms and rates" -> TermsAndRates(state, act, draft, cancel = back)
                        "Forecast" -> ForecastFields(state, act, draft) { dirty = true }
                        "Actual receipt" -> ReceiptFields(state, act, draft, cancel = back)
                        else -> {
                            if (activityUnavailable) CuenoraNotice("Account activity unavailable",
                                "Open account activity again to retry this account.", NoticeTone.Error)
                            SavingsAccountDetail(state, recordedBalance, recordTransfer, viewActivity, dirty || draft.receiptEdited || draft.hasUnsavedInterest) { tab = it }
                        }
                    }
                    if (tab == "Overview") {
                        TextButton(onClick = { dirty = false; act(SavingsIntent.Refresh) }, enabled = !state.busy) {
                            Text("Refresh savings")
                        }
                    }
                }
                SavingsStage.Review, SavingsStage.Uncertain -> {
                    Text(when {
                        state.stage == SavingsStage.Uncertain -> "Resolve original request"
                        isReceiptReview -> "Review interest receipt"
                        else -> "Review savings request"
                    }, style = if (isReceiptReview) MaterialTheme.typography.headlineMedium else MaterialTheme.typography.titleLarge,
                        modifier = Modifier.semantics { heading() })
                    state.action?.let { SavingsReview(it, state) }
                    if (isReceiptReview && !state.busy) {
                        (state.action as? SavingsAction.Receipt)?.let {
                            ReceiptEffectPreview(it, state, recordedBalance, receiptBalances)
                        }
                    }
                    CuenoraAction(when {
                        state.stage == SavingsStage.Uncertain -> "Retry original request"
                        isReceiptReview -> "Confirm interest receipt"
                        else -> "Apply configuration version"
                    }, { act(SavingsIntent.Confirm) }, busy = state.busy, modifier = Modifier.testTag("savings-confirm"))
                    if (state.stage == SavingsStage.Review) {
                        TextButton(onClick = { act(SavingsIntent.Edit) }, enabled = !state.busy) { Text("Keep editing") }
                        if (isReceiptReview) SavingsDetailAction("Cancel", !state.busy, back)
                    } else Text("The original account, date and details are retained securely. Receipts retain their original retry key. Nothing is replayed automatically; leaving does not discard the request.")
                }
                SavingsStage.Saved -> {
                    Text(if (state.action is SavingsAction.Receipt) {
                        "Request confirmed. Do not create a second receipt for the same bank credit."
                    } else "Configuration version confirmed. Your recorded balance is unchanged.")
                    CuenoraAction("Reload savings", { act(SavingsIntent.Refresh) })
                    CuenoraAction("Done", done)
                }
                SavingsStage.Failed -> CuenoraAction("Try again", { act(SavingsIntent.Refresh) })
                SavingsStage.Blocked -> Text("Return to Home to verify your email and confirm your profile time zone.")
                SavingsStage.Closed -> Unit
            }
            state.notice?.let { CuenoraNotice("Savings status", it, NoticeTone.Attention) }
            if (state.busy && state.stage == SavingsStage.Browsing) CuenoraLoading("Reading savings…")
        }
    }
}

@Composable
private fun SavingsAccountDetail(
    state: SavingsState,
    recordedBalance: Money?,
    recordTransfer: (() -> Unit)?,
    viewActivity: ((Boolean) -> Unit)?,
    dirty: Boolean,
    select: (String) -> Unit,
) {
    val account = state.account ?: return
    val status = if (account.status == AccountStatus.ARCHIVED) " · Archived" else ""
    Text("Savings account · ${account.currency.name}$status", style = MaterialTheme.typography.titleMedium)
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Recorded balance", style = MaterialTheme.typography.titleMedium)
        val balance = recordedBalance?.takeIf { it.currency == account.currency }
        Text(if (balance == null) "Recorded balance unavailable" else "${account.currency.name} ${accountAmount(balance)}",
            modifier = Modifier.testTag("savings-recorded-balance"),
            style = MaterialTheme.typography.headlineSmall, fontFamily = UiFont)
    }
    if (account.status == AccountStatus.ACTIVE && recordTransfer != null) {
        CuenoraAction("Record transfer", recordTransfer, busy = state.busy,
            unavailableReason = if (dirty) "Finish or discard your savings draft first." else null)
    }
    if (viewActivity != null) SavingsDetailAction("View account activity", !state.busy && !dirty) { viewActivity(false) }
    FinancialSection("Estimated interest") {
        if (state.estimate == null) {
            Text("No estimate available", style = MaterialTheme.typography.titleMedium)
            Text(when {
                state.terms.isEmpty() -> "Interest terms have not been configured. You can still track your recorded balance."
                state.rates.isEmpty() -> "Add a rate to calculate an estimate for a supported date range."
                else -> "Choose a date range and calculate an estimate. It is not part of your recorded balance."
            })
        } else {
            Text("A dated estimate is available. It is not part of your recorded balance.")
        }
        SavingsDetailAction("Configure interest", !state.busy) { select("Terms and rates") }
        SavingsDetailAction("Forecast", !state.busy) { select("Forecast") }
    }
    Text("Credited interest", style = MaterialTheme.typography.titleLarge, modifier = Modifier.semantics { heading() })
    if (viewActivity != null) SavingsDetailAction("View interest credited to this account", !state.busy && !dirty) { viewActivity(true) }
    SavingsDetailAction("Record credited interest", !state.busy) { select("Actual receipt") }
    Text("Record an actual receipt in the account that received it, even if that is another account.",
        style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
private fun SavingsDetailAction(label: String, enabled: Boolean, action: () -> Unit) {
    OutlinedButton(onClick = action, enabled = enabled, modifier = Modifier.fillMaxWidth().cuenoraFocus()) { Text(label) }
}

@Composable
private fun TermsAndRates(
    state: SavingsState,
    act: (SavingsIntent) -> Unit,
    draft: SavingsDraft,
    cancel: () -> Unit,
) {
    val account = state.account ?: return
    var frequencyMenu by remember { mutableStateOf(false) }
    var showHistory by remember { mutableStateOf(false) }
    var termsError by remember { mutableStateOf<String?>(null) }
    var rateError by remember { mutableStateOf<String?>(null) }
    Text("Interest terms", style = MaterialTheme.typography.headlineMedium, modifier = Modifier.semantics { heading() })
    Text("Optional terms for ${account.name.value}", style = MaterialTheme.typography.titleMedium)

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Rate basis", style = MaterialTheme.typography.labelLarge)
        Text("Nominal annual rate", style = MaterialTheme.typography.titleMedium)
        Text("Use only a rate stated as nominal annual. Effective and unspecified rates are not supported.",
            style = MaterialTheme.typography.bodySmall)
    }
    CuenoraField("Annual rate (%)", draft.rate, { draft.rate = it; rateError = null; draft.rateEdited = true },
        Modifier.testTag("savings-rate"), decimal = true, canonicalizeDecimal = true, enabled = !state.busy,
        supportingText = "This is an annual percentage, separate from payout frequency.")
    CuenoraDateField("Effective from", draft.termsDate, { draft.termsDate = it; termsError = null; rateError = null; draft.effectiveDateEdited = true },
        Modifier.testTag("savings-effective"), enabled = !state.busy,
        supportingText = "This explicit date applies to either version you choose to review.")

    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Payout frequency", style = MaterialTheme.typography.labelLarge)
        Box {
            OutlinedButton(onClick = { frequencyMenu = true }, enabled = !state.busy,
                modifier = Modifier.fillMaxWidth().cuenoraFocus().testTag("savings-payout-frequency")) {
                Text(draft.frequency?.replaceFirstChar { it.uppercase() } ?: "Choose payout frequency")
                Icon(Icons.Default.ArrowDropDown, contentDescription = null, modifier = Modifier.size(20.dp))
            }
            DropdownMenu(expanded = frequencyMenu, onDismissRequest = { frequencyMenu = false }) {
                listOf("daily", "monthly", "quarterly", "annual").forEach { frequency ->
                    DropdownMenuItem(text = { Text(frequency.replaceFirstChar { it.uppercase() }) }, onClick = {
                        draft.frequency = frequency
                        termsError = null
                        frequencyMenu = false
                        draft.termsEdited = true
                    })
                }
            }
        }
        Text("Daily, monthly, quarterly, or annually.", style = MaterialTheme.typography.bodySmall)
    }
    Text("Projected capitalization (choose explicitly)", style = MaterialTheme.typography.labelLarge)
    FilterChip(selected = draft.capitalize == true, enabled = !state.busy,
        onClick = { draft.capitalize = true; termsError = null; draft.termsEdited = true }, label = { Text("Reinvest projected payouts") })
    FilterChip(selected = draft.capitalize == false, enabled = !state.busy,
        onClick = { draft.capitalize = false; termsError = null; draft.termsEdited = true }, label = { Text("Exclude projected payouts") })

    FinancialSection("Calculation policies") {
        Text("Payout timing: end of the payout period.")
        Text("Day-count basis: actual calendar-year days (365 or 366).")
        Text("Balance timing: daily closing balance.")
        Text("Rounding: half-even at the end of each payout period.")
        Text("These rules apply to Cuenora estimates, not to the bank's actual payments.", style = MaterialTheme.typography.bodySmall)
    }
    Text("You can record actual interest without configuring an estimate.", style = MaterialTheme.typography.bodySmall)
    Text("Review payout and capitalization terms separately from the annual rate.", style = MaterialTheme.typography.bodySmall)
    CuenoraAction("Review terms", {
        val date = savingsDateOrNull(draft.termsDate)
        val frequency = draft.frequency
        val capitalize = draft.capitalize
        if (date == null || frequency == null || capitalize == null) {
            termsError = "Enter a valid date and choose payout frequency and capitalization."
        } else {
            termsError = null
            act(SavingsIntent.Review(SavingsAction.Terms(account.id, SavingsTermsCommand(date, frequency, capitalize))))
        }
    }, busy = state.busy)
    termsError?.let { CuenoraNotice("Terms need more information", it, NoticeTone.Error) }

    SavingsDetailAction("Review rate", !state.busy) {
        val command = savingsDateOrNull(draft.termsDate)?.let {
            runCatching { SavingsRateCommand(it, draft.rate) }.getOrNull()
        }
        if (command == null) {
            rateError = "Enter a valid date and a nonnegative nominal annual percentage with at most six decimal places."
        } else {
            rateError = null
            act(SavingsIntent.Review(SavingsAction.Rate(account.id, command)))
        }
    }
    rateError?.let { CuenoraNotice("Rate needs more information", it, NoticeTone.Error) }
    SavingsDetailAction(if (showHistory) "Hide rate history" else "View rate history", !state.busy) {
        showHistory = !showHistory
    }
    if (showHistory) InterestVersionHistory(state, act)
    SavingsDetailAction("Cancel", !state.busy, cancel)
}

@Composable
private fun InterestVersionHistory(state: SavingsState, act: (SavingsIntent) -> Unit) {
    Text("Immutable terms history", style = MaterialTheme.typography.titleLarge, modifier = Modifier.semantics { heading() })
    Text("Versions cannot be edited or deleted, including future versions. A different value at an existing date conflicts.")
    if (state.terms.isEmpty()) Text("No configured terms.")
    state.terms.forEach { version ->
        Text("${savingsDate(version.terms.effectiveOn)} · ${version.terms.payoutFrequency} · projected capitalization: ${if (version.terms.capitalize) "reinvest" else "exclude"}")
    }
    if (state.termsCursor != null) TextButton(onClick = { act(SavingsIntent.MoreTerms) }, enabled = !state.busy) { Text("Load more terms") }
    Text("Nominal annual rate history", style = MaterialTheme.typography.titleLarge, modifier = Modifier.semantics { heading() })
    if (state.rates.isEmpty()) Text("No configured rates.")
    state.rates.forEach { Text("${savingsDate(it.rate.effectiveOn)} · ${it.rate.nominalAnnualPercent}% nominal annual") }
    if (state.ratesCursor != null) TextButton(onClick = { act(SavingsIntent.MoreRates) }, enabled = !state.busy) { Text("Load more rates") }
    TextButton(onClick = { act(SavingsIntent.Refresh) }, enabled = !state.busy) { Text("Refresh savings") }
}

@Composable
private fun ForecastFields(state: SavingsState, act: (SavingsIntent) -> Unit, draft: SavingsDraft, dirty: () -> Unit) {
    Text("Choose an inclusive 1–366 day forecast range, starting today or later in your confirmed profile zone.")
    CuenoraDateField("Start date", draft.start, { draft.start = it; dirty() },
        Modifier.testTag("savings-start"), enabled = !state.busy)
    CuenoraDateField("End date", draft.end, { draft.end = it; dirty() },
        Modifier.testTag("savings-end"), enabled = !state.busy)
    CuenoraAction("Calculate estimate", { act(SavingsIntent.Forecast(draft.start, draft.end)) }, busy = state.busy)
    Text("Estimate only — no balance or realized income changes.")
    Text("The current posted balance is held flat. Future deposits, withdrawals and actual interest credits are not predicted. Prior accrual is excluded; this is not a guaranteed next bank payout.")
    state.estimate?.let { estimate ->
        Text("Requested range: ${savingsDate(estimate.start)} to ${savingsDate(estimate.end)}")
        CuenoraAmount("Posted snapshot", estimate.currency.name, accountAmount(estimate.postedBalance))
        Text("Snapshot date: ${savingsDate(estimate.balanceAsOf)} · profile zone: ${state.zone ?: "Unavailable"}")
        Text("${estimate.terms.payoutFrequency} payouts · projected capitalization: ${if (estimate.terms.capitalize) "reinvest" else "exclude"}")
        if (estimate.partialFirstPeriod) Text("Partial first period: interest before the start date is not included.")
        Text("Nominal annual percentage, daily closing balance, actual calendar-year days and period-end half-even rounding.")
        estimate.rates.forEach { segment ->
            Text("${savingsDate(segment.start)} to ${savingsDate(segment.end)}: ${segment.nominalAnnualPercent}% nominal annual / ${segment.daysInYear} days (effective ${savingsDate(segment.effectiveOn)})")
        }
        estimate.periods.forEach { period ->
            Text("Period: ${savingsDate(period.start)} to ${savingsDate(period.end)}")
            Text("Exact accrued minor units: ${period.accrual.numerator}/${period.accrual.denominator}")
            Text(period.projectedPayout?.let { "Projected payout: $it ${estimate.currency.name}" } ?: "Open period: no rounded payout yet.")
        }
    }
}

@Composable
private fun ReceiptFields(state: SavingsState, act: (SavingsIntent) -> Unit, draft: SavingsDraft, cancel: () -> Unit) {
    val origin = state.account ?: return
    var error by remember { mutableStateOf<String?>(null) }
    var showAccounts by remember { mutableStateOf(false) }
    val receivers = state.receivingAccounts.filter { it.status == AccountStatus.ACTIVE && it.ownerId == origin.ownerId }
    val receiver = receivers.firstOrNull { it.id == draft.receiver }
    Text("Record credited interest", style = MaterialTheme.typography.headlineMedium, modifier = Modifier.semantics { heading() })
    Text("Record interest only after it has been received.", style = MaterialTheme.typography.titleMedium)
    FinancialSection("Savings account", modifier = Modifier.testTag("savings-receipt-origin")) {
        Text("${origin.name.value} · ${origin.currency.name}")
    }
    CuenoraField("Actual amount received", draft.amount, { draft.amount = it; draft.receiptEdited = true },
        Modifier.testTag("savings-actual-amount"), decimal = true, canonicalizeDecimal = true, enabled = !state.busy,
        supportingText = "Enter the actual amount, even when it differs from an estimate.")
    CuenoraDateField("Date received", draft.receiptDate, { draft.receiptDate = it; draft.receiptEdited = true },
        Modifier.testTag("savings-actual-date"), enabled = !state.busy)
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text("Receiving account", style = MaterialTheme.typography.labelLarge)
        Box {
            OutlinedButton(onClick = { showAccounts = true }, enabled = !state.busy && receivers.isNotEmpty(),
                modifier = Modifier.fillMaxWidth().cuenoraFocus().testTag("savings-receiver-picker")) {
                Text(receiver?.let { "${it.name.value} · ${it.currency.name}" } ?: "Choose a receiving account")
                Icon(Icons.Default.ArrowDropDown, contentDescription = null, modifier = Modifier.size(20.dp))
            }
            DropdownMenu(expanded = showAccounts, onDismissRequest = { showAccounts = false }) {
                receivers.forEach { account ->
                    DropdownMenuItem(text = { Text("${account.name.value} · ${account.currency.name}") }, onClick = {
                        draft.receiver = account.id
                        draft.receiptEdited = true
                        error = null
                        showAccounts = false
                    })
                }
            }
        }
        Text("Choose the account where the interest was credited.", style = MaterialTheme.typography.bodySmall)
    }
    if (receivers.isEmpty()) {
        CuenoraNotice("No receiving accounts available", "Refresh savings to retry the account read.", NoticeTone.Attention)
    }
    CuenoraField("Description (optional)", draft.description, { draft.description = it; draft.receiptEdited = true },
        Modifier.testTag("savings-description"), enabled = !state.busy)
    Text("Currency: ${receiver?.currency?.name ?: "From the receiving account"} · profile zone: ${state.zone ?: "Confirm from Home"}",
        style = MaterialTheme.typography.bodySmall)
    error?.let { CuenoraNotice("Receiving account required", it, NoticeTone.Error) }
    CuenoraAction("Review actual receipt", {
        if (receiver == null) error = "Choose the account that actually received the credit."
        else {
            error = null
            act(SavingsIntent.Review(SavingsAction.Receipt(receiver.id, draft.amount, receiver.currency,
                draft.receiptDate, draft.description.ifEmpty { null })))
        }
    }, busy = state.busy)
    SavingsDetailAction("Cancel", !state.busy, cancel)
    if (receivers.isEmpty()) TextButton(onClick = { act(SavingsIntent.Refresh) }, enabled = !state.busy) { Text("Refresh savings") }
}

@Composable
private fun ReceiptEffectPreview(
    receipt: SavingsAction.Receipt,
    state: SavingsState,
    recordedBalance: Money?,
    snapshots: List<AccountWithBalance>,
) {
    val origin = state.account
    val receiver = state.receivingAccounts.firstOrNull {
        it.id == receipt.account && it.status == AccountStatus.ACTIVE &&
            it.ownerId == origin?.ownerId && it.currency == receipt.currency
    }
    val before = receiver?.let { target ->
        snapshots.firstOrNull {
            it.account.id == target.id && it.account.ownerId == target.ownerId &&
                it.account.status == AccountStatus.ACTIVE && it.balance.currency == receipt.currency
        }?.balance
    }
    val credit = try {
        Json.decodeFromJsonElement(MoneyAmountSerializer(receipt.currency), JsonPrimitive(receipt.amount))
            .takeIf { it.minorUnits > 0 }
    } catch (_: SerializationException) { null }
    val currency = receipt.currency.name
    FinancialSection("Review the recorded effect") {
        if (before != null) {
            FinancialMetric("Recorded balance before", currency, accountAmount(before))
        }
        if (before != null && credit != null && before.minorUnits <= Long.MAX_VALUE - credit.minorUnits) {
            val after = Money(before.minorUnits + credit.minorUnits, receipt.currency)
            FinancialMetric("Estimated balance after recording", currency, accountAmount(after))
        } else Text("A receiving-account balance estimate is unavailable.")
        if (receiver != null && origin != null && origin.id != receiver.id && recordedBalance?.currency == origin.currency) {
            FinancialMetric("Savings unchanged", origin.currency.name, accountAmount(recordedBalance))
        }
        if (credit != null) FinancialMetric("Interest income", currency, accountAmount(credit))
        Text("Balance estimates use the last recorded balance.", style = MaterialTheme.typography.bodySmall)
    }
}

@Composable
private fun SavingsReview(action: SavingsAction, state: SavingsState) {
    if (action !is SavingsAction.Receipt) Text("Configuration account: " +
        (if (state.account?.id == action.account) state.account!!.name.value
        else "Original savings account (${action.account.highBits}:${action.account.lowBits})"))
    when (action) {
        is SavingsAction.Terms -> {
            Text("Effective date: ${savingsDate(action.command.effectiveOn)}")
            Text("Payout frequency: ${action.command.payoutFrequency}")
            Text("Projected capitalization: ${if (action.command.capitalize) "reinvest" else "exclude"}")
            Text("Nominal annual; actual calendar-year days; daily closing balance; period-end half-even rounding.")
            Text("Adds an immutable terms version. No balance or realized income changes.")
        }
        is SavingsAction.Rate -> {
            Text("Effective date: ${savingsDate(action.command.effectiveOn)}")
            Text("Nominal annual percentage: ${action.command.nominalAnnualPercent}%")
            Text("Adds an immutable rate version. No balance or realized income changes.")
        }
        is SavingsAction.Receipt -> {
            Text("Actual credited interest: ${action.amount} ${action.currency.name}")
            Text("Actual credit date: ${action.occurredOn}")
            Text("Receiving account: ${state.receivingAccounts.firstOrNull { it.id == action.account }?.name?.value ?: "Original account (${action.account.highBits}:${action.account.lowBits})"}")
            Text("Profile zone: ${state.zone ?: "Unavailable"}")
            action.description?.let { Text("Description: $it") }
            Text("Only the receiving account is credited. No second credit is added to savings.")
            Text("Included once in realized interest income. This records a bank credit; it does not move money at a bank.")
        }
    }
}
private fun savingsDate(date: BusinessDate) = "${date.year.toString().padStart(4, '0')}-${date.month.toString().padStart(2, '0')}-${date.day.toString().padStart(2, '0')}"
private fun savingsDateOrNull(text: String): BusinessDate? = runCatching {
    require(Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}").matches(text))
    BusinessDate(text.take(4).toInt(), text.substring(5, 7).toInt(), text.takeLast(2).toInt())
}.getOrNull()

private enum class SavingsDiscard { Screen, Terms, Receipt }

@Stable
private class SavingsDraft {
    var termsDate by mutableStateOf("")
    var frequency by mutableStateOf<String?>(null)
    var capitalize by mutableStateOf<Boolean?>(null)
    var rate by mutableStateOf("")
    var start by mutableStateOf("")
    var end by mutableStateOf("")
    var receiver by mutableStateOf<AccountId?>(null)
    var amount by mutableStateOf("")
    var receiptDate by mutableStateOf("")
    var description by mutableStateOf("")
    var receiptEdited by mutableStateOf(false)
    var termsEdited by mutableStateOf(false)
    var rateEdited by mutableStateOf(false)
    var effectiveDateEdited by mutableStateOf(false)
    val hasUnsavedInterest: Boolean get() = termsEdited || rateEdited || effectiveDateEdited

    fun confirmedInterestVersion(action: SavingsAction?) {
        // A shared date may still be part of the unconfirmed version.
        when (action) {
            is SavingsAction.Terms -> {
                rateEdited = rateEdited || (effectiveDateEdited && rate.isNotBlank())
                termsEdited = false
                effectiveDateEdited = false
            }
            is SavingsAction.Rate -> {
                termsEdited = termsEdited || (effectiveDateEdited && (frequency != null || capitalize != null))
                rateEdited = false
                effectiveDateEdited = false
            }
            else -> Unit
        }
    }

    fun clearReceipt() {
        receiver = null
        amount = ""
        receiptDate = ""
        description = ""
        receiptEdited = false
    }

    fun clearTerms() {
        termsDate = ""
        frequency = null
        capitalize = null
        rate = ""
        termsEdited = false
        rateEdited = false
        effectiveDateEdited = false
    }
}

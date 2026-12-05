package org.cuenora.android.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLocale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import org.cuenora.shared.domain.AccountType
import org.cuenora.shared.domain.CategoryId
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.history.HistoryReader
import org.cuenora.shared.insights.*
import org.cuenora.shared.planning.ExactDecimal
import org.cuenora.shared.planning.PlanningScreenState
import org.cuenora.shared.planning.PlanningSession
import java.math.BigDecimal
import java.text.NumberFormat

@Composable
fun InsightsScreen(
    session: InsightsSession,
    submit: (suspend () -> Unit) -> Unit,
    categoryHistory: HistoryReader,
    planning: PlanningSession? = null,
    onAccounts: (() -> Unit)? = null,
    onSavings: (() -> Unit)? = null,
    onTransactions: (dateFrom: String, dateTo: String, categoryId: CategoryId?) -> Unit,
) {
    val state by session.state.collectAsState()
    val balanceState = planning?.state?.collectAsState()?.value
    val overviewScroll = rememberScrollState()
    val coroutineScope = rememberCoroutineScope()
    var categoryScope by remember(session) { mutableStateOf<InsightsCategoryScope?>(null) }
    LaunchedEffect(session) { submit { session.loadIfNeeded() } }
    LaunchedEffect(planning) { if (planning != null) submit { planning.loadIfNeeded() } }
    val detail = categoryScope
    if (detail != null) {
        InsightsCategoryScreen(detail, categoryHistory, submit,
            back = { categoryScope = null },
            changeReportFilters = {
                categoryScope = null
                session.editDates()
                coroutineScope.launch { overviewScroll.scrollTo(0) }
            },
        )
        return
    }
    Column(
        Modifier.fillMaxSize().testTag("insights-screen").verticalScroll(overviewScroll)
            .padding(horizontal = 20.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        InsightsHeading("Insights", headline = true)
        state.range?.let { range ->
            OutlinedButton(onClick = session::editDates, enabled = !state.busy && !state.editingDates,
                modifier = Modifier.fillMaxWidth().cuenoraFocus()) {
                Text("${range.dateFrom} through ${range.dateTo}")
            }
        }
        if (state.editingDates) {
            OutlinedTextField(state.draftFrom, { session.changeDateDraft(dateFrom = it) }, label = { Text("From (YYYY-MM-DD)") }, modifier = Modifier.fillMaxWidth().testTag("insights-date-from"))
            OutlinedTextField(state.draftTo, { session.changeDateDraft(dateTo = it) }, label = { Text("Through (YYYY-MM-DD)") }, modifier = Modifier.fillMaxWidth().testTag("insights-date-to"))
            state.dateError?.let { Text(it, color = MaterialTheme.colorScheme.error) }
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { submit { session.applyDateDraft() } }, enabled = !state.busy) { Text("Apply dates") }
                TextButton(onClick = session::cancelDateDraft, enabled = !state.busy) { Text("Cancel") }
            }
        } else {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (state.range == null) {
                    TextButton(onClick = session::editDates, enabled = !state.busy) { Text("Change dates") }
                }
                TextButton(onClick = { submit { session.resetDateRange() } }, enabled = !state.busy) { Text("Current month") }
                TextButton(onClick = { submit { session.refresh(); planning?.refresh() } },
                    enabled = !state.busy && balanceState?.loading != true) { Text("Refresh insights") }
            }
        }
        if (state.busy) CuenoraLoading("Reading three separate reports…")
        state.error?.let { failure ->
            CuenoraNotice("Insights unavailable", when ((failure as? org.cuenora.shared.network.ApiFailure.Http)?.status) {
                401 -> "Sign in again to read financial reports."
                403 -> "Report access is unavailable. Confirm your profile and retry."
                else -> "Check your connection and try again. No financial records were changed."
            }, NoticeTone.Error)
            TextButton(onClick = { submit { session.refresh() } }, enabled = !state.busy) { Text("Try again") }
        }
        state.report?.let { report ->
            InsightsCurrencyPicker(state.selectedCurrency, report.currencies.map { it.currency }, session::selectCurrency)
            report.currencies.firstOrNull { it.currency == state.selectedCurrency }?.let { row ->
                val locale = LocalLocale.current.platformLocale
                val format = remember(locale) {
                    NumberFormat.getNumberInstance(locale).apply {
                        minimumFractionDigits = 2
                        maximumFractionDigits = 2
                    }
                }
                fun amount(value: String): String = "${row.currency.name} ${format.format(value.toBigDecimal())}"
                val net = row.netFlow.toBigDecimal()
                val netSign = when (net.signum()) { -1 -> "−"; 1 -> "+"; else -> "" }

                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    InsightsNote("Recorded income and spending by inclusive business date.")
                    InsightsMetric("Income", amount(row.income), Modifier.testTag("insights-income"))
                    InsightsMetric("Spending", amount(row.expenses), Modifier.testTag("insights-spending"))
                    HorizontalDivider()
                    InsightsHeading("Net flow")
                    Text("$netSign${amount(net.abs().toPlainString())}", style = MaterialTheme.typography.headlineLarge)
                    InsightsNote("Income minus spending. Not an account balance or money guaranteed available to save. Totals are separate by currency.")
                    OutlinedButton(onClick = { onTransactions(report.range.dateFrom, report.range.dateTo, null) },
                        modifier = Modifier.fillMaxWidth().cuenoraFocus()) {
                        Text("Open broader transaction history for these dates")
                    }
                }
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    InsightsHeading("Spending by category")
                    InsightsNote("Total category spending · ${amount(row.distributionExpenses)}")
                    if (row.distributionExpenses == "0.00") InsightsNote("No percentage distribution for zero category spending.")
                    row.categories.forEach { category ->
                        val title = category.name ?: "Uncategorized"
                        val share = category.percentage?.toBigDecimal()
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            InsightsMetric(title, amount(category.expenses) + (share?.let {
                                " · ${it.stripTrailingZeros().toPlainString()}%"
                            } ?: ""))
                            if (share != null && row.distributionExpenses != "0.00") {
                                InsightsShareBar(share, category.code ?: "uncategorized")
                            }
                            OutlinedButton(onClick = {
                                categoryScope = InsightsCategoryScope(report.range, row.currency, category, row.distributionExpenses)
                            }, modifier = Modifier.fillMaxWidth().cuenoraFocus().testTag("insights-category-${category.code ?: "uncategorized"}")) {
                                Text("View category: $title")
                            }
                        }
                    }
                    InsightsNote("Realized income and expenses include accountless activity. Transfers, opening balances, voids, planned payments and forecasts are excluded.")
                }
                CurrentRecordedBalances(
                    balanceState, row.currency, ::amount, onAccounts, onSavings,
                    retry = { if (planning != null) submit { planning.refresh() } },
                )
                if (row.months.isNotEmpty()) {
                    InsightsHeading("Monthly trends")
                    row.months.forEach { month ->
                        TextButton(onClick = { onTransactions(month.dateFrom, month.dateTo, null) },
                            modifier = Modifier.fillMaxWidth().testTag("insights-month-${month.month}")) {
                            Text("${month.month} · ${amount(month.income)} income · ${amount(month.expenses)} expenses · ${amount(month.netFlow)} net")
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun InsightsCurrencyPicker(selected: Currency, currencies: List<Currency>, select: (Currency) -> Unit) {
    var expanded by remember { mutableStateOf(false) }
    BoxWithConstraints(Modifier.fillMaxWidth()) {
        OutlinedButton(onClick = { expanded = true }, modifier = Modifier.fillMaxWidth().cuenoraFocus()) {
            Text("Currency: ${selected.name}")
            Icon(Icons.Default.ArrowDropDown, contentDescription = null)
        }
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }, modifier = Modifier.width(maxWidth)) {
            currencies.forEach { currency ->
                DropdownMenuItem(text = { Text(currency.name) }, onClick = {
                    expanded = false
                    select(currency)
                })
            }
        }
    }
}

@Composable
private fun CurrentRecordedBalances(
    state: PlanningScreenState?,
    currency: Currency,
    amount: (String) -> String,
    onAccounts: (() -> Unit)?,
    onSavings: (() -> Unit)?,
    retry: () -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        InsightsHeading("Current recorded balances")
        val snapshot = state?.planning
        when {
            snapshot != null -> {
                val accounts = snapshot.accounts.filter { it.currency == currency }
                if (accounts.isEmpty()) InsightsNote("No ${currency.name} accounts in this snapshot.")
                else {
                    InsightsMetric("All ${currency.name} accounts", amount(ExactDecimal.sum(accounts.map { it.currentBalance })))
                    InsightsMetric("Of which savings", amount(ExactDecimal.sum(
                        accounts.filter { it.type == AccountType.SAVINGS }.map { it.currentBalance },
                    )))
                }
            }
            state?.loading == true -> CuenoraLoading("Loading current balances…")
            else -> {
                InsightsNote("Current balances unavailable.")
                if (state?.failure != null) TextButton(onClick = retry) { Text("Retry current balances") }
            }
        }
        InsightsNote("Current amounts, not period totals. Savings is already included; estimates are excluded.")
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            onAccounts?.let { OutlinedButton(onClick = it, modifier = Modifier.cuenoraFocus()) { Text("View accounts") } }
            onSavings?.let { OutlinedButton(onClick = it, modifier = Modifier.cuenoraFocus()) { Text("View savings") } }
        }
    }
}

@Composable
private fun InsightsHeading(title: String, headline: Boolean = false) {
    Text(title, style = if (headline) MaterialTheme.typography.headlineMedium else MaterialTheme.typography.titleLarge,
        modifier = Modifier.semantics { heading() })
}

@Composable
private fun InsightsNote(message: String) {
    Text(message, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
private fun InsightsMetric(label: String, value: String, modifier: Modifier = Modifier) {
    FlowRow(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, modifier = Modifier.padding(end = 8.dp))
        Text(value, fontWeight = FontWeight.SemiBold)
    }
}

@Composable
private fun InsightsShareBar(percentage: BigDecimal, key: String) {
    // The fractional Float is only a layout width; the displayed percentage stays exact.
    val width = percentage.movePointLeft(2).coerceIn(BigDecimal.ZERO, BigDecimal.ONE).toFloat()
    Box(Modifier.fillMaxWidth().height(8.dp).background(MaterialTheme.colorScheme.surfaceVariant)) {
        Box(Modifier.fillMaxWidth(width).fillMaxHeight().background(MaterialTheme.colorScheme.primary)
            .testTag("insights-share-$key"))
    }
}

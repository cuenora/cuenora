package org.cuenora.android.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLocale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.domain.TransactionId
import org.cuenora.shared.domain.TransactionKind
import org.cuenora.shared.domain.TransactionState
import org.cuenora.shared.history.HistoryReader
import org.cuenora.shared.insights.InsightsCategory
import org.cuenora.shared.insights.InsightsDateRange
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.repository.TransactionQuery
import java.text.NumberFormat

internal data class InsightsCategoryScope(
    val range: InsightsDateRange,
    val currency: Currency,
    val category: InsightsCategory,
    val distributionExpenses: String,
) {
    val title get() = category.name ?: "Uncategorized"
    val filters get() = HistoryFilterDraft(
        from = range.dateFrom, to = range.dateTo, category = category.id,
        kind = TransactionKind.EXPENSE, currency = currency,
    )
}

/** The history endpoint cannot express a null category or exclude voided expenses. */
private class InsightsCategoryHistory(private val reader: HistoryReader, private val scope: InsightsCategoryScope) :
    HistoryReader by reader {
    override suspend fun list(query: TransactionQuery) = run {
        val from = query.dateFrom
        val to = query.dateTo
        if (from == null || to == null || query.categoryId != scope.category.id || query.currency != scope.currency ||
            query.kind != TransactionKind.EXPENSE || query.account != null) {
            return@run RepositoryResult.Failure(ApiFailure.InvalidResponse(200, null))
        }
        when (val result = reader.list(query)) {
            is RepositoryResult.Failure -> result
            is RepositoryResult.Success -> RepositoryResult.Success(result.value.copy(
                items = result.value.items.filter { record ->
                    val event = record.transaction
                    event.kind == TransactionKind.EXPENSE && event.state == TransactionState.POSTED &&
                        event.amount.currency == scope.currency && event.categoryId == scope.category.id &&
                        event.occurredOn >= from && event.occurredOn <= to
                },
            ))
        }
    }
}

@Composable
internal fun InsightsCategoryScreen(
    scope: InsightsCategoryScope,
    reader: HistoryReader,
    submit: (suspend () -> Unit) -> Unit,
    back: () -> Unit,
    changeReportFilters: () -> Unit,
) {
    val browser = remember(scope, reader) { TransactionBrowser(InsightsCategoryHistory(reader, scope)) }
    val state by browser.state.collectAsState()
    val listState = rememberLazyListState()
    var selectedId by remember(browser) { mutableStateOf<TransactionId?>(null) }
    val selected = state.items.firstOrNull { it.transaction.id == selectedId }?.transaction
    val accessDenied = (state.failure as? ApiFailure.Http)?.status in setOf(401, 403)

    suspend fun applyScope() {
        browser.openFilters()
        browser.updateDraft(scope.filters)
        browser.applyFilters()
    }

    LaunchedEffect(browser) { submit { applyScope() } }
    DisposableEffect(browser) { onDispose { browser.clear() } }
    BackHandler { if (selected == null) back() else selectedId = null }
    if (selected != null) {
        TransactionRecordDetail(selected, state, backLabel = scope.title, back = { selectedId = null })
        return
    }

    val locale = LocalLocale.current.platformLocale
    val formatter = remember(locale) {
        NumberFormat.getNumberInstance(locale).apply {
            minimumFractionDigits = 2
            maximumFractionDigits = 2
        }
    }
    fun amount(value: String) = "${scope.currency.name} ${formatter.format(value.toBigDecimal())}"
    LazyColumn(
        Modifier.fillMaxSize().testTag("insights-category-detail"), state = listState,
        contentPadding = PaddingValues(horizontal = 20.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        item { TextButton(onClick = back, modifier = Modifier.cuenoraFocus()) { Text("← Insights") } }
        if (!accessDenied) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(scope.title, style = MaterialTheme.typography.headlineMedium, modifier = Modifier.semantics { heading() })
                    Text("${scope.range.dateFrom} through ${scope.range.dateTo} · ${scope.currency.name}")
                    Text("Recorded spending", style = MaterialTheme.typography.titleMedium)
                    Text(amount(scope.category.expenses), style = MaterialTheme.typography.headlineLarge)
                    scope.category.percentage?.takeUnless { scope.distributionExpenses == "0.00" }?.let {
                        val share = it.toBigDecimal().stripTrailingZeros().toPlainString()
                        Text("$share% of ${amount(scope.distributionExpenses)} total spending")
                    }
                }
            }
            item {
                Text("Contributing transactions", style = MaterialTheme.typography.titleLarge,
                    modifier = Modifier.semantics { heading() })
            }
        }
        if (state.busy) item { CuenoraLoading("Loading contributing transactions…") }
        if (state.failure != null) item {
            CuenoraNotice("Contributors unavailable",
                if (accessDenied) "Sign in again or verify your email to read these records."
                else "Check your connection and try again. No records were changed.", NoticeTone.Error)
            TextButton(onClick = { submit {
                when {
                    browser.state.value.applied != scope.filters -> applyScope()
                    browser.state.value.loaded -> browser.loadMore()
                    else -> browser.refresh()
                }
            } }, enabled = !state.busy) { Text("Try again") }
        }
        if (state.loaded && !state.busy && state.items.isEmpty() && state.nextCursor == null && state.failure == null) item {
            Text("No matching transactions")
        }
        items(state.items, key = { it.transaction.id.toString() }) { record ->
            val event = record.transaction
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(event.description?.takeIf { it.isNotBlank() } ?: scope.title, style = MaterialTheme.typography.titleMedium)
                Text(amount(accountAmount(event.amount)), style = MaterialTheme.typography.titleLarge)
                Text("${overviewDate(event.occurredOn)} · Expense")
                Text(event.accountId?.let { "Account: ${state.accountLabels[it] ?: "Account unavailable"}" } ?: "No account assigned")
                HorizontalDivider()
                CuenoraAction("View transaction", { selectedId = event.id },
                    Modifier.testTag("insights-contributor-${event.id}"))
                if (event.accountId == null) {
                    Text("This expense counts in spending reports without changing an account balance.",
                        style = MaterialTheme.typography.bodyMedium)
                }
            }
        }
        if (state.loaded && state.nextCursor != null && state.failure == null) item {
            TextButton(onClick = { submit { browser.loadMore() } }, enabled = !state.busy) {
                Text("Load more transactions")
            }
        }
        item {
            if (!accessDenied) Text("Transactions are read separately from the report.", style = MaterialTheme.typography.bodySmall)
            OutlinedButton(onClick = changeReportFilters, modifier = Modifier.fillMaxWidth().cuenoraFocus()) {
                Text("Change report filters")
            }
        }
    }
}

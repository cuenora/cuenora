package org.cuenora.android.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import org.cuenora.shared.domain.*
import org.cuenora.shared.planning.ExactDecimal

@Composable
internal fun SavingsOverviewScreen(
    browser: AccountBrowser,
    submit: (suspend () -> Unit) -> Unit,
    back: () -> Unit,
    add: (() -> Unit)?,
    transfer: () -> Unit,
    open: (Account) -> Unit,
    receipt: (Account) -> Unit,
) {
    val state by browser.state.collectAsState()
    LaunchedEffect(browser) { submit { browser.loadIfNeeded() } }
    SavingsOverviewPanel(state, back,
        retry = { submit { if (state.loaded && state.nextCursor != null) browser.loadMore() else browser.refresh() } },
        more = { submit { browser.loadMore() } }, add, transfer, open, receipt)
}

/** The totals are a subset of Accounts, not a second balance or a forecast. */
@Composable
internal fun SavingsOverviewPanel(
    state: AccountBrowserState,
    back: () -> Unit,
    retry: () -> Unit,
    more: () -> Unit,
    add: (() -> Unit)?,
    transfer: () -> Unit,
    open: (Account) -> Unit,
    receipt: (Account) -> Unit,
) {
    val savings = state.items.filter { it.account.type == AccountType.SAVINGS }
    val activeSavings = savings.filter { it.account.status == AccountStatus.ACTIVE }
    val partial = state.nextCursor != null
    var chooseReceipt by remember { mutableStateOf(false) }
    val overviewScroll = rememberScrollState()
    val receiptScroll = rememberScrollState()
    val goBack = { if (chooseReceipt) chooseReceipt = false else back() }
    BackHandler(onBack = goBack)
    Scaffold(containerColor = MaterialTheme.colorScheme.background, contentWindowInsets = WindowInsets.safeDrawing) { padding ->
        Column(Modifier.fillMaxSize().padding(padding).consumeWindowInsets(padding)
            .verticalScroll(if (chooseReceipt) receiptScroll else overviewScroll).padding(24.dp).testTag("savings-overview"),
            verticalArrangement = Arrangement.spacedBy(16.dp)) {
            TextButton(onClick = goBack, contentPadding = PaddingValues(0.dp), modifier = Modifier.cuenoraFocus()) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = null, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text(if (chooseReceipt) "Savings" else "Home")
            }
            Text(if (chooseReceipt) "Choose a savings account" else "Savings",
                style = MaterialTheme.typography.headlineMedium, modifier = Modifier.semantics { heading() })
            if (chooseReceipt) {
                Text("Choose the savings account whose interest you are recording. In the form, select the account that actually received the credit.")
                activeSavings.forEach { item ->
                    TextButton(onClick = { chooseReceipt = false; receipt(item.account) }, modifier = Modifier.cuenoraFocus()) {
                        Text("${item.account.name.value} · ${item.account.currency.name}")
                    }
                }
                if (activeSavings.isEmpty() && !partial) Text("No active savings accounts are available.")
                if (state.failure != null) {
                    TextButton(onClick = retry, modifier = Modifier.cuenoraFocus()) { Text("Try again") }
                } else if (partial) {
                    TextButton(onClick = more, enabled = !state.busy, modifier = Modifier.cuenoraFocus()) { Text("Load more accounts") }
                }
            } else {
                if (state.busy || !state.loaded && state.failure == null) CuenoraLoading("Reading savings…")
                if (state.failure != null) {
                    CuenoraNotice("Savings unavailable", "Try again. No records were changed.", NoticeTone.Error)
                    TextButton(onClick = retry, modifier = Modifier.cuenoraFocus()) { Text("Try again") }
                }
                Currency.entries.forEach { currency ->
                    val group = savings.filter { it.account.currency == currency }
                    if (group.isNotEmpty()) {
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text("${if (partial) "Partial recorded savings" else "Recorded savings"} · ${currency.name}",
                                style = MaterialTheme.typography.titleMedium, modifier = Modifier.semantics { heading() })
                            Text("${currency.name} ${ExactDecimal.sum(group.map { accountAmount(it.balance) })}",
                                modifier = Modifier.testTag("savings-total-${currency.name}"),
                                style = MaterialTheme.typography.headlineSmall, fontFamily = UiFont)
                        }
                    }
                }
                if (savings.isNotEmpty()) Text("Already included in your account totals.",
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                if (partial) Text("More accounts must be loaded to show complete savings totals.")
                if (state.loaded && !partial && savings.isEmpty()) Text("No savings accounts yet.")

                CuenoraAction("Add savings account", { add?.invoke() }, unavailableReason = if (add == null) "Account creation is busy." else null)
                savings.forEach { item ->
                    val account = item.account
                    Row(Modifier.fillMaxWidth().cuenoraFocus().clickable(role = Role.Button) { open(account) }
                        .padding(vertical = 12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalAlignment = Alignment.Top) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(account.name.value, style = MaterialTheme.typography.titleMedium)
                            val status = if (account.status == AccountStatus.ARCHIVED) " · Archived" else ""
                            Text("Savings account · ${account.currency.name}$status", style = MaterialTheme.typography.bodySmall)
                            Text("${account.currency.name} ${accountAmount(item.balance)}",
                                style = MaterialTheme.typography.titleLarge, fontFamily = UiFont)
                        }
                        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null)
                    }
                    HorizontalDivider()
                }
                if (partial && state.failure == null) {
                    TextButton(onClick = more, enabled = !state.busy, modifier = Modifier.cuenoraFocus()) { Text("Load more accounts") }
                }
                OutlinedButton(onClick = transfer, enabled = activeSavings.isNotEmpty(),
                    modifier = Modifier.fillMaxWidth().cuenoraFocus()) { Text("Record transfer") }
                Text("Record money moved into or out of savings as a transfer. It is not income or spending.")
                Text("Interest is optional", style = MaterialTheme.typography.titleMedium, modifier = Modifier.semantics { heading() })
                Text("You can track savings without interest terms. Estimates and actual receipts stay separate.")
                OutlinedButton(onClick = {
                    if (activeSavings.size == 1 && !partial) receipt(activeSavings.single().account) else chooseReceipt = true
                }, enabled = activeSavings.isNotEmpty(), modifier = Modifier.fillMaxWidth().cuenoraFocus()) {
                    Text("Record credited interest")
                }
            }
        }
    }
}

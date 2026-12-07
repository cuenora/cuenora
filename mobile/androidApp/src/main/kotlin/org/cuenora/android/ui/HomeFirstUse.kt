package org.cuenora.android.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import org.cuenora.shared.history.HistoryReader
import org.cuenora.shared.repository.AccountListQuery
import org.cuenora.shared.repository.Page
import org.cuenora.shared.repository.RepositoryResult
import org.cuenora.shared.repository.TransactionQuery

@Composable
internal fun HomeFirstUse(
    eligible: Boolean,
    history: HistoryReader,
    revision: Int,
    submit: (suspend () -> Unit) -> Unit,
    addAccount: () -> Unit,
    addEnabled: Boolean,
    recordIncome: () -> Unit,
    recordExpense: () -> Unit,
    viewTransactions: () -> Unit,
    viewRecurrence: () -> Unit,
    overview: @Composable () -> Unit,
) {
    if (!eligible) {
        overview()
        return
    }

    var firstUse by remember(history, revision) { mutableStateOf<Boolean?>(null) }
    DisposableEffect(history, revision) {
        var current = true
        // An authorized read can renew the session. Leaving Home discards the result, not the renewal.
        submit read@{
            if (!current) return@read
            val noAccounts = history.accounts(AccountListQuery(limit = 1)).isEmptyPage()
            if (!current) return@read
            // Do not infer this from the Transactions tab's filtered or cached results.
            val empty = noAccounts && history.list(TransactionQuery(limit = 1)).isEmptyPage()
            if (current) firstUse = empty
        }
        onDispose { current = false }
    }
    when (firstUse) {
        null -> CuenoraLoading("Loading overview…")
        false -> overview()
        true -> Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Text("Your overview starts here", style = MaterialTheme.typography.headlineMedium,
                modifier = Modifier.semantics { heading() })
            Text("Add an account to see its recorded balance and plan upcoming payments.")
            CuenoraAction("Add account", addAccount, unavailableReason = if (addEnabled) null else "Account setup is already in progress.")

            Text("No account yet? You can still record.", style = MaterialTheme.typography.titleLarge,
                modifier = Modifier.semantics { heading() })
            Text("Income and expenses without an account appear in reports without changing a balance.")
            FirstUseRecordingButton("Record income", recordIncome)
            FirstUseRecordingButton("Record expense", recordExpense)
            TextButton(onClick = viewTransactions, modifier = Modifier.cuenoraFocus()) { Text("View transactions") }
            Text("You can also plan an expense without assigning an account.")
            TextButton(onClick = viewRecurrence, modifier = Modifier.cuenoraFocus()) { Text("View recurrence") }
        }
    }
}

private fun RepositoryResult<Page<*>>.isEmptyPage(): Boolean =
    this is RepositoryResult.Success && value.items.isEmpty() && value.nextCursor == null

@Composable
private fun FirstUseRecordingButton(label: String, onClick: () -> Unit) {
    OutlinedButton(onClick = onClick, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).cuenoraFocus()) {
        Text(label)
    }
}

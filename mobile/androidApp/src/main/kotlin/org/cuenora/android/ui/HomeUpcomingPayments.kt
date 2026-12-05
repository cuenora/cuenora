package org.cuenora.android.ui

import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.ensureActive
import org.cuenora.shared.network.ApiFailure
import org.cuenora.shared.planning.AccountPlanning
import org.cuenora.shared.recurrence.OccurrenceReviewTarget
import org.cuenora.shared.recurrence.OccurrenceState
import org.cuenora.shared.recurrence.RecurrenceOccurrence
import org.cuenora.shared.repository.Page
import org.cuenora.shared.repository.RepositoryResult
import kotlin.coroutines.coroutineContext

private data class UpcomingPageRequest(val cursor: String? = null, val attempt: Int = 0)
private data class UpcomingRows(
    val rows: List<RecurrenceOccurrence> = emptyList(),
    val next: String? = null,
    val seenCursors: Set<String> = emptySet(),
    val loading: Boolean = true,
    val failure: ApiFailure? = null,
)

/** Show materialized planned occurrences, never future projections. */
@Composable
internal fun HomeUpcomingPayments(
    planning: AccountPlanning,
    load: suspend (String?) -> RepositoryResult<Page<RecurrenceOccurrence>>,
    review: (OccurrenceReviewTarget) -> Unit,
    viewRecurrence: () -> Unit,
) {
    var request by remember(planning.through, planning.asOf, load) { mutableStateOf(UpcomingPageRequest()) }
    var state by remember(planning.through, planning.asOf, load) { mutableStateOf(UpcomingRows()) }
    LaunchedEffect(planning.through, planning.asOf, load, request) {
        val cursor = request.cursor
        state = state.copy(loading = true, failure = null)
        val result = load(cursor)
        coroutineContext.ensureActive()
        state = when (result) {
            is RepositoryResult.Failure -> {
                if ((result.error as? ApiFailure.Http)?.status in setOf(401, 403)) {
                    UpcomingRows(loading = false, failure = result.error)
                } else state.copy(loading = false, failure = result.error)
            }
            is RepositoryResult.Success -> {
                val page = result.value
                // The endpoint is ordered by due date; crossing the cutoff ends the Home list.
                val next = page.nextCursor?.takeUnless { page.items.any { it.dueOn > planning.through } }
                if (next != null && next in state.seenCursors) {
                    state.copy(loading = false, failure = ApiFailure.InvalidResponse(200, null))
                } else {
                    val pageRows = page.items.filter { it.state == OccurrenceState.PLANNED && it.dueOn <= planning.through }
                    UpcomingRows((state.rows + pageRows).distinctBy { it.id }, next,
                        state.seenCursors + listOfNotNull(next), loading = false)
                }
            }
        }
    }

    state.rows.forEach { occurrence ->
        val title = occurrence.description?.takeIf { it.isNotBlank() } ?: "Recurring expense"
        val account = occurrence.accountId?.let { id ->
            planning.accounts.firstOrNull { it.id == id }?.name ?: "Account unavailable"
        } ?: "No account assigned"
        Column(Modifier.fillMaxWidth().testTag("home-upcoming-${occurrence.id}"),
            verticalArrangement = Arrangement.spacedBy(4.dp)) {
            FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(title, modifier = Modifier.padding(end = 8.dp), style = MaterialTheme.typography.titleMedium)
                Text("${occurrence.amount.currency.name} ${accountAmount(occurrence.amount)}", fontWeight = FontWeight.SemiBold)
            }
            Text("${overviewDate(occurrence.dueOn)} · Planned", style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant)
            Text(account)
            OutlinedButton(onClick = { review(OccurrenceReviewTarget(occurrence.id, occurrence.ruleId)) },
                enabled = !state.loading && state.failure == null, modifier = Modifier.fillMaxWidth().cuenoraFocus()) {
                Text("Review $title")
            }
        }
    }
    when {
        state.loading -> CuenoraLoading("Loading upcoming payments…")
        state.failure != null -> {
            CuenoraNotice("Upcoming payments unavailable", "Check your connection or sign in again and retry.", NoticeTone.Error)
            TextButton(onClick = {
                request = if ((state.failure as? ApiFailure.Http)?.status in setOf(401, 403)) {
                    UpcomingPageRequest(attempt = request.attempt + 1)
                } else request.copy(attempt = request.attempt + 1)
            }) { Text("Retry upcoming payments") }
        }
        state.next != null -> TextButton(onClick = { request = UpcomingPageRequest(state.next) }) { Text("Load more payments") }
        state.rows.isEmpty() -> Text("No generated payments are planned through this date.")
    }
    OutlinedButton(onClick = viewRecurrence, modifier = Modifier.fillMaxWidth().cuenoraFocus()) { Text("View recurrence") }
    Text("Review a payment to record it after you have paid it.", style = MaterialTheme.typography.bodySmall)
}

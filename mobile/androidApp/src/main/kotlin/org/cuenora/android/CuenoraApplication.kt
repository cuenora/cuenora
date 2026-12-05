package org.cuenora.android

import android.app.Application
import kotlinx.coroutines.*
import org.cuenora.shared.accounts.AuthenticatedAccountReader
import org.cuenora.shared.auth.AuthSession
import org.cuenora.shared.auth.HttpAuthRepository
import org.cuenora.shared.network.ApiClient
import org.cuenora.shared.session.AndroidSessionStore
import org.cuenora.shared.onboarding.*
import org.cuenora.shared.repository.IdempotencyKey
import java.util.Calendar
import java.util.TimeZone
import java.util.Locale
import java.util.UUID

class CuenoraApplication : Application() {
    // Lazy: loading the app/test process alone must not construct transport or read credentials.
    val authentication by lazy { NativeAuthentication(this) }
}

/** Process lifetime, not Activity lifetime: recreation cannot race two refresh coordinators. */
class NativeAuthentication(application: Application) {
    private val client = ApiClient()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var active: Job? = null
    val session = AuthSession(HttpAuthRepository(client), AndroidSessionStore(application))

    private val pendingAccounts = AndroidPendingAccountStore(application)
    fun newOnboarding() = OnboardingSession(AuthenticatedOnboardingBackend(session, client), pendingAccounts,
        { IdempotencyKey(UUID.randomUUID().toString()) }, ::profileToday)

    private val pendingTransactions = org.cuenora.shared.recording.AndroidPendingTransactionStore(application)
    fun newRecording() = org.cuenora.shared.recording.authenticatedRecordingSession(session, client, pendingTransactions,
        { IdempotencyKey(UUID.randomUUID().toString()) }, ::profileToday)

    private val pendingRecurrences = org.cuenora.shared.recurrence.AndroidRecurrenceJournal(application,
        org.cuenora.shared.config.BackendConfig.BASE_URL)
    fun newRecurrence() = org.cuenora.shared.recurrence.authenticatedRecurrenceSession(session, client, pendingRecurrences,
        org.cuenora.shared.config.BackendConfig.BASE_URL, { IdempotencyKey(UUID.randomUUID().toString()) }, ::profileToday)

    fun newOccurrenceReview(target: org.cuenora.shared.recurrence.OccurrenceReviewTarget) =
        org.cuenora.shared.recurrence.AuthenticatedRecurrenceSession(session, client, pendingRecurrences,
            org.cuenora.shared.config.BackendConfig.BASE_URL, { IdempotencyKey(UUID.randomUUID().toString()) },
            ::profileToday, reviewTarget = target)

    private val pendingSavings = org.cuenora.shared.savings.AndroidSavingsJournal(application,
        org.cuenora.shared.config.BackendConfig.BASE_URL)
    fun newSavings() = org.cuenora.shared.savings.authenticatedSavingsSession(session, client, pendingSavings,
        org.cuenora.shared.config.BackendConfig.BASE_URL, { IdempotencyKey(UUID.randomUUID().toString()) }, ::profileToday)

    private val pendingVoids = org.cuenora.shared.history.AndroidPendingTransactionVoidStore(application)
    fun newTransactionVoid() = org.cuenora.shared.history.authenticatedTransactionVoidSession(session, client, pendingVoids,
        { IdempotencyKey(UUID.randomUUID().toString()) })

    private val expenseEditJournal = org.cuenora.shared.history.AndroidExpenseEditJournal(application)
    fun newExpenseEdit() = org.cuenora.shared.history.authenticatedExpenseEditSession(
        session, client, expenseEditJournal, { IdempotencyKey(UUID.randomUUID().toString()) },
    )

    fun newAccountArchive() = org.cuenora.shared.accounts.AuthenticatedAccountArchive(session, client)

    fun newHistoryReader() = org.cuenora.shared.history.AuthenticatedHistoryReader(session, client)

    fun newAccountReader() = AuthenticatedAccountReader(session, client)

    fun newPlanningReader() = org.cuenora.shared.planning.AuthenticatedPlanningReader(session, client)

    fun newInsights() = org.cuenora.shared.insights.InsightsSession(
        org.cuenora.shared.insights.AuthenticatedInsightsReader(session, client, ::profileToday))

    fun execute(action: suspend () -> Unit) { scope.launch { action() } }

    fun submit(action: suspend () -> Unit) {
        if (active?.isActive == true) return
        active = scope.launch { action() }
    }
}

/** API23-compatible calendar projection, never a silent unknown-zone-to-GMT fallback. */
private fun profileToday(zone: String): String? {
    if (zone !in TimeZone.getAvailableIDs()) return null
    val calendar = Calendar.getInstance(TimeZone.getTimeZone(zone), Locale.ROOT)
    return "%04d-%02d-%02d".format(Locale.ROOT, calendar.get(Calendar.YEAR),
        calendar.get(Calendar.MONTH) + 1, calendar.get(Calendar.DAY_OF_MONTH))
}

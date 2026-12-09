package org.cuenora.shared.auth

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.launch
import org.cuenora.shared.accounts.AuthenticatedAccountReader
import org.cuenora.shared.accounts.IosAccounts
import org.cuenora.shared.config.BackendConfig
import org.cuenora.shared.history.AuthenticatedHistoryReader
import org.cuenora.shared.history.IosHistory
import org.cuenora.shared.network.ApiClient
import org.cuenora.shared.onboarding.AuthenticatedOnboardingBackend
import org.cuenora.shared.onboarding.IosOnboarding
import org.cuenora.shared.onboarding.IosPendingAccountStore
import org.cuenora.shared.onboarding.OnboardingSession
import org.cuenora.shared.onboarding.iosBusinessToday
import org.cuenora.shared.dashboard.IosDashboard
import org.cuenora.shared.insights.AuthenticatedInsightsReader
import org.cuenora.shared.insights.InsightsSession
import org.cuenora.shared.planning.AuthenticatedPlanningReader
import org.cuenora.shared.recurrence.IosRecurrence
import org.cuenora.shared.recurrence.IosRecurrenceJournal
import org.cuenora.shared.recurrence.authenticatedRecurrenceSession
import org.cuenora.shared.recording.IosPendingTransactionStore
import org.cuenora.shared.recording.IosRecording
import org.cuenora.shared.recording.authenticatedRecordingSession
import org.cuenora.shared.repository.IdempotencyKey
import org.cuenora.shared.savings.IosSavings
import org.cuenora.shared.savings.IosSavingsJournal
import org.cuenora.shared.savings.authenticatedSavingsSession
import org.cuenora.shared.session.KeychainSessionStore
import platform.Foundation.NSUUID

/** Credential-free projection for the SwiftUI host. */
class IosAuthPresentation(
    val state: AuthState,
    val isSubmitting: Boolean,
    val onboarding: IosOnboarding?,
    val accounts: IosAccounts?,
    val recording: IosRecording?,
    val history: IosHistory?,
    val recurrence: IosRecurrence?,
    val savings: IosSavings?,
    val dashboard: IosDashboard?,
)

/** One instance per app process; called and observed on the main thread. */
class IosAuthentication(baseUrl: String) {
    constructor() : this(BackendConfig.BASE_URL)

    private val api = ApiClient(baseUrl = baseUrl)
    private val session = AuthSession(HttpAuthRepository(api), KeychainSessionStore(baseUrl))
    private val pendingAccounts = IosPendingAccountStore(baseUrl)
    private val recordingOrigin = baseUrl
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val submitting = MutableStateFlow(false)
    private var observation: Job? = null
    private var onboarding: IosOnboarding? = null
    private var accounts: IosAccounts? = null
    private var recording: IosRecording? = null
    private var history: IosHistory? = null
    private var recurrence: IosRecurrence? = null
    private var savings: IosSavings? = null
    private var dashboard: IosDashboard? = null

    fun observe(observer: (IosAuthPresentation) -> Unit) {
        observation?.cancel()
        observation = scope.launch {
            combine(session.state, submitting) { state, busy ->
                if (state.phase != AuthPhase.SignedIn && state.phase != AuthPhase.Renewing) {
                    retireSignedInFeatures()
                } else if (onboarding == null && state.phase == AuthPhase.SignedIn && !busy) {
                    val writer = OnboardingSession(
                        AuthenticatedOnboardingBackend(session, api),
                        pendingAccounts,
                        { IdempotencyKey(NSUUID().UUIDString.lowercase()) },
                        ::iosBusinessToday,
                    )
                    val browser = IosAccounts(AuthenticatedAccountReader(session, api), scope)
                    accounts = browser
                    val timeline = IosHistory(AuthenticatedHistoryReader(session, api), scope)
                    history = timeline
                    val recorder = authenticatedRecordingSession(
                        session, api, IosPendingTransactionStore(recordingOrigin),
                        { IdempotencyKey(NSUUID().UUIDString.lowercase()) }, ::iosBusinessToday,
                    )
                    recording = IosRecording(recorder, scope, browser::refreshAfterPosting, timeline::refreshAfterPosting)
                    recurrence = IosRecurrence(
                        authenticatedRecurrenceSession(
                            session, api, IosRecurrenceJournal(recordingOrigin), recordingOrigin,
                            { IdempotencyKey(NSUUID().UUIDString.lowercase()) }, ::iosBusinessToday,
                        ),
                        scope, browser::refreshAfterPosting, timeline::refreshAfterPosting,
                    )
                    savings = IosSavings(
                        authenticatedSavingsSession(
                            session, api, IosSavingsJournal(recordingOrigin), recordingOrigin,
                            { IdempotencyKey(NSUUID().UUIDString.lowercase()) }, ::iosBusinessToday,
                        ),
                        scope, browser::refreshAfterPosting, timeline::refreshAfterPosting,
                    )
                    dashboard = IosDashboard(
                        AuthenticatedPlanningReader(session, api),
                        InsightsSession(AuthenticatedInsightsReader(session, api, ::iosBusinessToday)),
                        scope,
                    )
                    onboarding = IosOnboarding(writer, scope) {
                        browser.invalidate()
                        timeline.invalidateAccounts()
                    }
                }
                IosAuthPresentation(state, busy, onboarding, accounts, recording, history, recurrence, savings, dashboard)
            }.collect(observer)
        }
    }

    fun activate() {
        scope.launch {
            session.restore()
            session.renewIfNeeded()
        }
    }

    fun login(email: String, password: String) = submit { session.login(email, password) }

    fun register(email: String, password: String) = submit { session.register(email, password) }

    fun logout() = submit {
        retireSignedInFeatures()
        session.logout()
    }

    private fun retireSignedInFeatures() {
        onboarding?.retire()
        accounts?.retire()
        recording?.retire()
        recurrence?.retire()
        recurrence = null
        savings?.retire()
        savings = null
        dashboard?.retire()
        dashboard = null
        history?.retire()
        history = null
        recording = null
        onboarding = null
        accounts = null
    }

    // Reject overlapping UI actions without tying in-flight credential changes to a view lifetime.
    private fun submit(action: suspend () -> Unit) {
        if (submitting.value) return
        submitting.value = true
        scope.launch {
            try {
                action()
            } finally {
                submitting.value = false
            }
        }
    }
}

package org.cuenora.shared.auth

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.launch
import org.cuenora.shared.config.BackendConfig
import org.cuenora.shared.network.ApiClient
import org.cuenora.shared.session.KeychainSessionStore

/** Credential-free projection for the SwiftUI host. */
class IosAuthPresentation(
    val state: AuthState,
    val isSubmitting: Boolean,
)

/** One instance per app process; called and observed on the main thread. */
class IosAuthentication(baseUrl: String) {
    constructor() : this(BackendConfig.BASE_URL)

    private val api = ApiClient(baseUrl = baseUrl)
    private val session = AuthSession(HttpAuthRepository(api), KeychainSessionStore(baseUrl))
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val submitting = MutableStateFlow(false)
    private var observation: Job? = null

    fun observe(observer: (IosAuthPresentation) -> Unit) {
        observation?.cancel()
        observation = scope.launch {
            combine(session.state, submitting) { state, busy ->
                IosAuthPresentation(state, busy)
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
        session.logout()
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

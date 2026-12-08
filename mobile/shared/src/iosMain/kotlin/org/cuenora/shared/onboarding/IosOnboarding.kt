package org.cuenora.shared.onboarding

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import org.cuenora.shared.validation.AccountForm
import org.cuenora.shared.validation.ValidationIssue
import platform.Foundation.NSDate
import platform.Foundation.NSDateFormatter
import platform.Foundation.NSLocale
import platform.Foundation.NSTimeZone
import platform.Foundation.timeZoneWithName

/** UI state does not expose the owner identifier or any authentication credential. */
class IosOnboardingPresentation internal constructor(internal val source: OnboardingState) {
    val stage: OnboardingStage = source.stage
    val isBusy: Boolean = source.busy
    val confirmedZone: String? = source.profile?.timeZone
    val form: AccountForm? = source.form
    val notice: OnboardingNotice? = source.notice
    val issues: List<ValidationIssue> = source.issues
}

/** One main-thread facade per authenticated lifetime; business rules stay in OnboardingSession. */
class IosOnboarding internal constructor(
    private val session: OnboardingSession,
    private val scope: CoroutineScope,
    private val accountCreated: () -> Unit,
) {
    private var observation: Job? = null
    private var started = false

    fun observe(observer: (IosOnboardingPresentation) -> Unit) {
        observation?.cancel()
        observation = scope.launch {
            session.state.collect { observer(IosOnboardingPresentation(it)) }
        }
        if (!started) {
            started = true
            load()
        }
    }

    fun load() { scope.launch { session.load() } }
    fun requestVerification() { scope.launch { session.requestVerification() } }
    fun confirmVerification(token: String) { scope.launch { session.confirmVerification(token) } }
    fun confirmZone(zone: String) { scope.launch { session.confirmZone(zone) } }
    fun save(confirmed: IosOnboardingPresentation) {
        scope.launch {
            // A second scene must not submit a different draft than the one it displayed.
            if (session.state.value !== confirmed.source) return@launch
            session.save()
            if (session.state.value.stage == OnboardingStage.Complete) accountCreated()
        }
    }
    fun begin() = session.begin()
    fun edit() = session.edit()
    fun cancel() = session.cancel()
    fun review(form: AccountForm) = session.review(form)

    internal fun retire() {
        observation?.cancel()
        observation = null
        session.clear()
    }
}

internal fun iosBusinessToday(zone: String): String? {
    val timeZone = NSTimeZone.timeZoneWithName(zone) ?: return null
    return NSDateFormatter().apply {
        locale = NSLocale(localeIdentifier = "en_US_POSIX")
        this.timeZone = timeZone
        dateFormat = "yyyy-MM-dd"
    }.stringFromDate(NSDate())
}

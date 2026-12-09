package org.cuenora.shared.dashboard

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import org.cuenora.shared.domain.BusinessDate
import org.cuenora.shared.domain.Currency
import org.cuenora.shared.insights.InsightsSession
import org.cuenora.shared.insights.InsightsState
import org.cuenora.shared.planning.AuthenticatedPlanningReader
import org.cuenora.shared.planning.ExactDecimal
import org.cuenora.shared.planning.PlanningScreenState
import org.cuenora.shared.planning.PlanningSession
import org.cuenora.shared.repository.businessDate
import org.cuenora.shared.repository.wireDate

/** Read-only bridge; refreshes belong to the signed-in lifetime, not a SwiftUI task. */
class IosDashboard internal constructor(
    private val reader: AuthenticatedPlanningReader,
    private val insights: InsightsSession,
    private val scope: CoroutineScope,
) {
    private val planning = PlanningSession(reader)
    private var planningObservation: Job? = null
    private var insightsObservation: Job? = null

    fun observePlanning(observer: (PlanningScreenState) -> Unit) {
        planningObservation?.cancel()
        planningObservation = scope.launch { planning.state.collect(observer) }
    }

    fun observeInsights(observer: (InsightsState) -> Unit) {
        insightsObservation?.cancel()
        insightsObservation = scope.launch { insights.state.collect(observer) }
    }

    fun openPlanning() { scope.launch { planning.loadIfNeeded() } }
    fun refreshPlanning() { scope.launch { planning.refresh() } }
    fun planThrough(date: String?) {
        val through = if (date == null) null else runCatching { businessDate(date) }.getOrNull() ?: return
        scope.launch { planning.applyThrough(through) }
    }

    fun openInsights() { scope.launch { insights.loadIfNeeded() } }
    fun refreshInsights() { scope.launch { insights.refresh() } }
    fun resetInsights() { scope.launch { insights.resetDateRange() } }
    fun pickCurrency(currency: Currency) = insights.selectCurrency(currency)
    fun applyInsights(from: String, to: String) {
        scope.launch {
            if (insights.state.value.busy) return@launch
            insights.changeDateDraft(dateFrom = from, dateTo = to)
            insights.applyDateDraft()
        }
    }

    fun dateText(date: BusinessDate) = wireDate(date)
    fun sumPosted(values: List<String>) = ExactDecimal.sum(values)

    internal fun retire() {
        reader.clear()
        planning.clear()
        insights.clear()
        planningObservation?.cancel()
        insightsObservation?.cancel()
        planningObservation = null
        insightsObservation = null
    }
}

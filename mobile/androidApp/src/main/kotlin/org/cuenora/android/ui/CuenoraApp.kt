package org.cuenora.android.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.AccountBox
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import org.cuenora.shared.SharedModule

internal enum class Destination(val label: String, val icon: ImageVector) {
    Home("Home", Icons.Default.Home),
    Accounts("Accounts", Icons.Default.AccountBox),
    Transactions("Transactions", Icons.AutoMirrored.Filled.List),
    Insights("Insights", Icons.Default.Info),
}

/** Destination requests stay inside the authenticated graph, not a second back stack. */
internal val LocalDestinationNavigation = staticCompositionLocalOf<(Destination) -> Unit> { {} }

internal class DestinationRequest(val destination: Destination, val consumed: () -> Unit)
internal val LocalDestinationRequest = staticCompositionLocalOf<DestinationRequest?> { null }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CuenoraApp(accountsContent: (@Composable () -> Unit)? = null, transactionsContent: (@Composable () -> Unit)? = null,
    insightsContent: (@Composable () -> Unit)? = null, recordActivity: (() -> Unit)? = null,
    homeContent: (@Composable () -> Unit)? = null) {
    val nav = rememberNavController()
    val entry by nav.currentBackStackEntryAsState()
    val route = entry?.destination?.route ?: Destination.Home.name
    val selected = Destination.entries.firstOrNull { it.name == route }
    val fontScale = LocalDensity.current.fontScale
    val sessionAction = LocalSessionNavigationAction.current
    val destinationRequest = LocalDestinationRequest.current
    var showDestinations by rememberSaveable { mutableStateOf(false) }
    var showSettings by rememberSaveable { mutableStateOf(false) }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        // Short native tab labels fit standard phones; retain an explicit picker for narrow/large-text layouts.
        val useList = maxWidth < 360.dp || fontScale > 1.2f
        val useRail = maxWidth >= 600.dp && !useList
        fun navigate(destination: Destination) {
            nav.navigate(destination.name) {
                popUpTo(nav.graph.findStartDestination().id) { saveState = true }
                launchSingleTop = true
                restoreState = true
            }
        }
        LaunchedEffect(destinationRequest) {
            destinationRequest?.let {
                navigate(it.destination)
                it.consumed()
            }
        }
        Row {
            if (useRail) {
                NavigationRail(modifier = Modifier.testTag("navigation-rail")) {
                    Destination.entries.forEach { destination ->
                        NavigationRailItem(
                            modifier = Modifier.testTag("nav-${destination.name}").cuenoraFocus(),
                            selected = selected == destination, onClick = { navigate(destination) },
                            icon = { Icon(destination.icon, contentDescription = null) },
                            label = { Text(destination.label, style = MaterialTheme.typography.labelSmall) },
                        )
                    }
                }
            }
            Scaffold(
                topBar = {
                    TopAppBar(
                        title = { Text(selected?.label ?: "Base components",
                            modifier = Modifier.testTag("destination-title").semantics { heading() }) },
                        navigationIcon = {
                            if (selected == null) {
                                IconButton(onClick = { nav.popBackStack() }) {
                                    Icon(Icons.AutoMirrored.Filled.ArrowBack, "Back")
                                }
                            } else if (useList) {
                                IconButton(onClick = { showDestinations = true }) {
                                    Icon(Icons.AutoMirrored.Filled.List, "Choose destination")
                                }
                            }
                        },
                        actions = {
                            if (selected == Destination.Home && recordActivity != null) {
                                IconButton(onClick = recordActivity, modifier = Modifier.testTag("record-activity-action")) {
                                    Icon(Icons.Default.Add, contentDescription = "Record activity")
                                }
                            }
                            if (selected != null) {
                                IconButton(onClick = { showSettings = true }) {
                                    Icon(Icons.Default.Settings, "Settings")
                                }
                            }
                        },
                        modifier = Modifier.testTag("app-top-bar"),
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = MaterialTheme.colorScheme.background,
                            scrolledContainerColor = MaterialTheme.colorScheme.background,
                        ),
                    )
                },
                bottomBar = {
                    if (!useList && !useRail && selected != null) {
                        NavigationBar(modifier = Modifier.testTag("navigation-bar")) {
                            Destination.entries.forEach { destination ->
                                NavigationBarItem(
                                    modifier = Modifier.testTag("nav-${destination.name}").cuenoraFocus(),
                                    selected = selected == destination,
                                    onClick = { navigate(destination) },
                                    icon = { Icon(destination.icon, contentDescription = null) },
                                    label = { Text(if (destination == Destination.Transactions) "Activity" else destination.label, style = MaterialTheme.typography.labelSmall) },
                                )
                            }
                        }
                    }
                },
            ) { padding ->
                CompositionLocalProvider(LocalDestinationNavigation provides ::navigate) {
                    NavHost(
                        navController = nav, startDestination = Destination.Home.name,
                        modifier = Modifier.padding(padding).fillMaxSize(),
                        enterTransition = { EnterTransition.None }, exitTransition = { ExitTransition.None },
                        popEnterTransition = { EnterTransition.None }, popExitTransition = { ExitTransition.None },
                    ) {
                        Destination.entries.forEach { destination ->
                            composable(destination.name) {
                                if (destination == Destination.Accounts && accountsContent != null) accountsContent()
                                else if (destination == Destination.Transactions && transactionsContent != null) transactionsContent()
                                else if (destination == Destination.Home && homeContent != null) homeContent()
                                else if (destination == Destination.Insights && insightsContent != null) insightsContent()
                                else FoundationDestination(destination) { nav.navigate("components") { launchSingleTop = true } }
                            }
                        }
                        composable("components") { ComponentSpecimens() }
                    }
                }
            }
        }
        if (showDestinations) {
            AlertDialog(
                onDismissRequest = { showDestinations = false },
                title = { Text("Choose destination", modifier = Modifier.semantics { heading() }) },
                text = {
                    Column(
                        Modifier.fillMaxWidth().heightIn(max = 480.dp).verticalScroll(rememberScrollState())
                            .testTag("destination-list"),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Destination.entries.forEach { destination ->
                            TextButton(
                                onClick = { navigate(destination); showDestinations = false },
                                modifier = Modifier.fillMaxWidth().heightIn(min = (56 * fontScale).dp)
                                    .testTag("nav-${destination.name}").cuenoraFocus(),
                            ) { Text(destination.label) }
                        }
                    }
                },
                confirmButton = {},
                modifier = Modifier.testTag("destination-picker"),
            )
        }
        if (showSettings) {
            SettingsPanel(
                action = sessionAction,
                onDismiss = { showSettings = false },
            )
        }
        BackHandler(enabled = showSettings) { showSettings = false }
        BackHandler(enabled = showDestinations) { showDestinations = false }
    }
}

@Composable
private fun FoundationDestination(destination: Destination, onComponents: () -> Unit) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp),
    ) {
        Text("Cuenora", style = MaterialTheme.typography.displayLarge)
        CuenoraNotice(
            "Android foundation",
            "Navigation, theme and reusable controls. Financial screens are not connected yet.",
        )
        if (destination == Destination.Home) {
            Text("Made for Android", style = MaterialTheme.typography.headlineSmall)
            Text("A native foundation for clear financial records. No financial data is loaded or saved here.")
            TextButton(onClick = onComponents, modifier = Modifier.cuenoraFocus()) { Text("View base components") }
        } else {
            Text("${destination.label} will be connected in a later roadmap task.")
        }
        Text(SharedModule.name, style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun ComponentSpecimens() {
    var name by rememberSaveable { mutableStateOf("Everyday") }
    var showDiscard by rememberSaveable { mutableStateOf(false) }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp),
    ) {
        Text("Component specimens", style = MaterialTheme.typography.headlineMedium)
        Text("Synthetic examples only. Nothing is sent or saved.")
        CuenoraField("Account name", name, { name = it }, supportingText = "Choose a recognizable name.")
        CuenoraAction("Continue", {}, unavailableReason = "This preview does not submit records.")
        CuenoraAmount("Recorded · specimen", "SEK", "+1,250.00")
        CuenoraStatus("Planned · No balance effect")
        CuenoraNotice("Unavailable read", "Current data is unavailable. No balance is shown.", NoticeTone.Error)
        TextButton(onClick = { showDiscard = true }) { Text("Preview discard dialog") }
    }
    if (showDiscard) CuenoraDiscardDialog(
        onKeepEditing = { showDiscard = false },
        onDiscard = { name = ""; showDiscard = false },
    )
}

package org.cuenora.android.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun SettingsPanel(
    action: SessionNavigationAction?,
    onDismiss: () -> Unit,
) {
    // Keep the originating tab composed while Settings covers it, including any local drafts.
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Scaffold(
            modifier = Modifier.fillMaxSize().testTag("settings-panel"),
            topBar = {
                TopAppBar(
                    title = { Text("Settings", modifier = Modifier.semantics { heading() }) },
                    navigationIcon = {
                        IconButton(onClick = onDismiss, modifier = Modifier.testTag("settings-back").cuenoraFocus()) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                        }
                    },
                )
            },
        ) { padding ->
            Column(
                Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(20.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text("Session", style = MaterialTheme.typography.titleLarge, modifier = Modifier.semantics { heading() })
                if (action != null) {
                    TextButton(
                        modifier = Modifier.testTag("auth-sign-out").cuenoraFocus(),
                        enabled = action.enabled,
                        onClick = {
                            if (action.enabled) {
                                onDismiss()
                                action.onSignOut()
                            }
                        },
                    ) { Text(action.label) }
                }
            }
        }
    }
}

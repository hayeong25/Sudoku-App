package dev.sudoku.offline

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val store = LocalGameStore(applicationContext)
        val factory = viewModelFactory { initializer { SudokuViewModel(store::load, store::save, store::reset) } }
        val model = ViewModelProvider(this, factory)[SudokuViewModel::class.java]

        setContent {
            val state by model.state.collectAsStateWithLifecycle()
            val game = state.game
            val session = state.session
            var confirmReset by rememberSaveable { mutableStateOf(false) }
            MaterialTheme(colorScheme = if (isSystemInDarkTheme()) darkColorScheme() else lightColorScheme()) {
                Surface(modifier = Modifier.fillMaxSize()) {
                    if (state.storageError || game == null) {
                        Box(
                            modifier = Modifier.windowInsetsPadding(WindowInsets.safeDrawing).padding(24.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(12.dp),
                            ) {
                                Text(
                                    text = stringResource(when {
                                        state.unreadableSave -> R.string.storage_unreadable
                                        state.storageError -> R.string.storage_error
                                        else -> R.string.loading
                                    }),
                                    textAlign = TextAlign.Center,
                                )
                                if (state.storageError) {
                                    Button(onClick = model::retry) { Text(stringResource(R.string.storage_retry)) }
                                }
                                if (state.unreadableSave) {
                                    TextButton(onClick = { confirmReset = true }) {
                                        Text(stringResource(R.string.storage_reset))
                                    }
                                }
                            }
                        }
                    } else {
                        SudokuScreen(
                            game = game,
                            selectedCell = state.selectedCell,
                            noteMode = state.noteMode,
                            onSelect = { model.select(it, session) },
                            onDigit = { model.digit(it, session) },
                            onNoteMode = { model.toggleNotes(session) },
                            onErase = { model.erase(session) },
                            onUndo = { model.undo(session) },
                            onNewGame = { model.newGame(game, session) },
                        )
                    }
                }
                if (confirmReset && state.unreadableSave) {
                    AlertDialog(
                        onDismissRequest = { confirmReset = false },
                        title = { Text(stringResource(R.string.storage_reset)) },
                        text = { Text(stringResource(R.string.discard_message)) },
                        confirmButton = {
                            Button(onClick = {
                                confirmReset = false
                                model.resetUnreadable()
                            }) { Text(stringResource(R.string.discard)) }
                        },
                        dismissButton = {
                            TextButton(onClick = { confirmReset = false }) { Text(stringResource(R.string.cancel)) }
                        },
                    )
                }
            }
        }
    }
}

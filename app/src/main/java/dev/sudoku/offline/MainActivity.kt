package dev.sudoku.offline

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import androidx.window.layout.FoldingFeature
import androidx.window.layout.WindowInfoTracker
import kotlinx.coroutines.flow.map

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val store = LocalGameStore(applicationContext)
        val factory = viewModelFactory { initializer { SudokuViewModel(store::load, store::save, store::reset) } }
        val model = ViewModelProvider(this, factory)[SudokuViewModel::class.java]
        val hingeBounds = WindowInfoTracker.getOrCreate(this).windowLayoutInfo(this).map { layout ->
            layout.displayFeatures.filterIsInstance<FoldingFeature>()
                .firstOrNull { it.isSeparating || it.occlusionType == FoldingFeature.OcclusionType.FULL }
                ?.bounds?.let { IntRect(it.left, it.top, it.right, it.bottom) }
        }

        setContent {
            val state by model.state.collectAsStateWithLifecycle()
            val hinge by hingeBounds.collectAsStateWithLifecycle(initialValue = null)
            val game = state.game
            val session = state.session
            var entryAnimationStarted by rememberSaveable { mutableStateOf(false) }
            var confirmReset by rememberSaveable { mutableStateOf(false) }
            var chooseDifficulty by rememberSaveable(session) { mutableStateOf(false) }
            var pendingPuzzleId by rememberSaveable(session) { mutableStateOf<String?>(null) }
            var showPrivacy by rememberSaveable { mutableStateOf(false) }
            val choosePuzzle = { current: SudokuGame, difficulty: SudokuDifficulty ->
                val nextPuzzleId = SudokuPuzzles.nextId(difficulty, current.puzzleId)
                if (state.canContinue) {
                    pendingPuzzleId = nextPuzzleId
                } else {
                    model.newGame(current, session, nextPuzzleId)
                }
            }
            BackHandler(enabled = state.showingGame && !state.storageError && !state.replacingPuzzle) {
                model.showEntry(session)
            }
            val colors = sudokuColors(isSystemInDarkTheme())
            MaterialTheme(colorScheme = colors) {
                Surface(modifier = Modifier.fillMaxSize(), color = colors.background) {
                    if (state.storageError || game == null || state.replacingPuzzle) {
                        SudokuViewport(hinge, Modifier.padding(24.dp)) {
                            Column(
                                modifier = Modifier.align(Alignment.Center).verticalScroll(rememberScrollState()),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(12.dp),
                            ) {
                                Text(
                                    modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                                    text = stringResource(when {
                                        state.unreadableSave -> R.string.storage_unreadable
                                        state.storageError -> R.string.storage_error
                                        state.replacingPuzzle -> R.string.starting_new_puzzle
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
                                TextButton(onClick = { showPrivacy = true }) {
                                    Text(stringResource(R.string.privacy_title))
                                }
                            }
                        }
                    } else if (!state.showingGame) {
                        EntryScreen(
                            separatingHinge = hinge,
                            canContinue = state.canContinue,
                            onContinue = { model.continueGame(session) },
                            onChooseDifficulty = { choosePuzzle(game, it) },
                            onShowPrivacy = { showPrivacy = true },
                            animateEntrance = !entryAnimationStarted,
                            onEntranceStarted = { entryAnimationStarted = true },
                        )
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
                            onNewGame = { chooseDifficulty = true },
                            separatingHinge = hinge,
                            confirmBeforeNewGame = false,
                            onShowPrivacy = { showPrivacy = true },
                        )
                    }
                }
                if (confirmReset && state.unreadableSave) {
                    SudokuAlertDialog(
                        separatingHinge = hinge,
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
                if (game != null && !state.storageError && !state.replacingPuzzle) {
                    if (state.showingGame && chooseDifficulty) {
                        DifficultyDialog(hinge, onDismiss = { chooseDifficulty = false }) { difficulty ->
                            chooseDifficulty = false
                            choosePuzzle(game, difficulty)
                        }
                    }
                    val replacement = state.puzzleReplacement
                    val nextPuzzleId = replacement?.puzzleId ?: pendingPuzzleId
                    if (nextPuzzleId != null) {
                        val dismissReplacement = {
                            pendingPuzzleId = null
                            if (replacement != null) model.dismissPuzzleReplacement(replacement, session)
                        }
                        SudokuAlertDialog(
                            separatingHinge = hinge,
                            onDismissRequest = dismissReplacement,
                            title = { Text(stringResource(R.string.discard_progress)) },
                            text = {
                                Text(stringResource(
                                    if (replacement == null) R.string.discard_message
                                    else R.string.discard_updated_message,
                                ))
                            },
                            confirmButton = {
                                Button(onClick = {
                                    pendingPuzzleId = null
                                    if (replacement == null) {
                                        model.newGame(game, session, nextPuzzleId)
                                    } else {
                                        model.confirmPuzzleReplacement(replacement, session)
                                    }
                                }) { Text(stringResource(R.string.discard)) }
                            },
                            dismissButton = {
                                TextButton(onClick = dismissReplacement) {
                                    Text(stringResource(R.string.cancel))
                                }
                            },
                        )
                    }
                }
                if (showPrivacy) {
                    PrivacyDialog(hinge, onDismiss = { showPrivacy = false })
                }
            }
        }
    }
}

@Composable
private fun PrivacyDialog(hinge: IntRect?, onDismiss: () -> Unit) {
    var showLicenses by rememberSaveable { mutableStateOf(false) }
    if (showLicenses) {
        val context = LocalContext.current
        val notices = remember(context) {
            context.assets.open("third-party-licenses.txt").bufferedReader().use { it.readText() }
        }
        val closeNotices = { showLicenses = false }
        SudokuAlertDialog(
            separatingHinge = hinge,
            onDismissRequest = closeNotices,
            title = { Text(stringResource(R.string.open_source_licenses)) },
            text = { Text(notices) },
            confirmButton = {
                TextButton(onClick = closeNotices) { Text(stringResource(R.string.close)) }
            },
        )
    } else {
        SudokuAlertDialog(
            separatingHinge = hinge,
            onDismissRequest = onDismiss,
            title = { Text(stringResource(R.string.privacy_title)) },
            text = { Text(stringResource(R.string.privacy_details)) },
            confirmButton = {
                TextButton(onClick = onDismiss) { Text(stringResource(R.string.close)) }
            },
            dismissButton = {
                TextButton(onClick = { showLicenses = true }) { Text(stringResource(R.string.open_source_licenses)) }
            },
        )
    }
}

@Composable
private fun DifficultyDialog(
    separatingHinge: IntRect?,
    onDismiss: () -> Unit,
    onChoose: (SudokuDifficulty) -> Unit,
) {
    SudokuAlertDialog(
        separatingHinge = separatingHinge,
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.choose_difficulty)) },
        text = {
            Column {
                for (difficulty in SudokuDifficulty.entries) {
                    val label = when (difficulty) {
                        SudokuDifficulty.EASY -> R.string.difficulty_easy
                        SudokuDifficulty.MEDIUM -> R.string.difficulty_medium
                        SudokuDifficulty.HARD -> R.string.difficulty_hard
                    }
                    TextButton(onClick = { onChoose(difficulty) }, modifier = Modifier.fillMaxWidth()) {
                        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterStart) {
                            Text(stringResource(label))
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.cancel)) }
        },
    )
}

package dev.sudoku.offline

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import java.io.IOException
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

internal class UnreadableSaveException(cause: Throwable? = null) : IOException(cause)

internal class PuzzleReplacement(val puzzleId: String, val expected: SudokuGame)

internal data class SudokuState(
    val game: SudokuGame? = null,
    val selectedCell: Int? = null,
    val noteMode: Boolean = false,
    val storageError: Boolean = false,
    val unreadableSave: Boolean = false,
    val session: Long = 0,
    val puzzleReplacement: PuzzleReplacement? = null,
    val replacingPuzzle: Boolean = false,
    val showingGame: Boolean = false,
) {
    val canContinue: Boolean
        get() = game != null && game.hasProgress && !game.isComplete
}

internal class SudokuViewModel(
    private val load: suspend () -> SudokuGame,
    private val save: suspend (SudokuGame) -> Unit,
    private val reset: suspend (SudokuGame) -> Unit = save,
) : ViewModel() {
    private val mutableState = MutableStateFlow(SudokuState())
    private val actions = Channel<suspend () -> Unit>(Channel.UNLIMITED)
    private val waitingEdits = ArrayDeque<suspend () -> Unit>()
    private var pendingSave: SudokuState? = null

    val state = mutableState.asStateFlow()

    init {
        viewModelScope.launch {
            loadGame()
            for (action in actions) action()
        }
    }

    fun continueGame(session: Long) = change(session) { state, _ ->
        if (state.canContinue) state.copy(showingGame = true) else state
    }

    fun showEntry(session: Long) = change(session) { state, _ ->
        state.copy(showingGame = false)
    }

    fun select(cell: Int, session: Long = state.value.session) = change(session) { state, game ->
        if (cell in game.values.indices) state.copy(selectedCell = cell) else state
    }

    fun digit(digit: Int, session: Long = state.value.session) = change(session) { state, game ->
        val cell = state.selectedCell
        if (cell == null) state else state.copy(game = game.input(cell, digit, state.noteMode))
    }

    fun toggleNotes(session: Long = state.value.session) = change(session) { state, _ ->
        state.copy(noteMode = !state.noteMode)
    }

    fun erase(session: Long = state.value.session) = change(session) { state, game ->
        val cell = state.selectedCell
        if (cell == null) state else state.copy(game = game.erase(cell))
    }

    fun undo(session: Long = state.value.session) = change(session) { state, game -> state.copy(game = game.undo()) }

    fun newGame(expected: SudokuGame, session: Long = state.value.session, nextPuzzleId: String? = null) =
        change(session) { state, game ->
            val ids = SudokuPuzzles.ids
            val nextId = nextPuzzleId ?: ids[(ids.indexOf(game.puzzleId) + 1) % ids.size]
            if (nextId !in ids) return@change state
            replacePuzzle(state, game, PuzzleReplacement(nextId, expected))
        }

    fun confirmPuzzleReplacement(replacement: PuzzleReplacement, session: Long) =
        change(session) { state, game ->
            if (state.puzzleReplacement === replacement) replacePuzzle(state, game, replacement) else state
        }

    fun dismissPuzzleReplacement(replacement: PuzzleReplacement, session: Long) =
        change(session) { state, _ ->
            if (state.puzzleReplacement === replacement) state.copy(puzzleReplacement = null) else state
        }

    private fun replacePuzzle(state: SudokuState, game: SudokuGame, request: PuzzleReplacement): SudokuState =
        if (game == request.expected) {
            SudokuState(
                game = SudokuPuzzles.newGame(request.puzzleId),
                session = state.session + 1,
                showingGame = true,
            )
        } else {
            state.copy(puzzleReplacement = PuzzleReplacement(request.puzzleId, game))
        }

    fun retry() {
        actions.trySend {
            if (mutableState.value.storageError) {
                val pending = pendingSave
                if (pending == null) {
                    loadGame()
                } else {
                    saveGame(pending)
                    while (pendingSave == null) {
                        val edit = waitingEdits.removeFirstOrNull() ?: break
                        edit()
                    }
                }
            }
        }
    }

    fun resetUnreadable() {
        actions.trySend {
            val current = mutableState.value
            if (current.unreadableSave) {
                val game = SudokuPuzzles.newGame()
                try {
                    reset(game)
                    mutableState.value = SudokuState(game = game, session = current.session + 1)
                } catch (_: IOException) {
                    loadGame()
                }
            }
        }
    }

    private fun change(session: Long, update: (SudokuState, SudokuGame) -> SudokuState) {
        val edit: suspend () -> Unit = {
            val current = mutableState.value
            val game = current.game
            if (game != null && !current.storageError && current.session == session) {
                val next = update(current, game)
                if (next.game == game) mutableState.value = next else saveGame(next)
            }
        }
        actions.trySend {
            if (pendingSave == null) edit() else waitingEdits.addLast(edit)
        }
    }

    private suspend fun loadGame() {
        try {
            mutableState.value = SudokuState(game = load())
        } catch (_: UnreadableSaveException) {
            mutableState.value = SudokuState(storageError = true, unreadableSave = true)
        } catch (_: IOException) {
            mutableState.value = SudokuState(storageError = true)
        }
    }

    private suspend fun saveGame(next: SudokuState) {
        val current = mutableState.value
        if (current.session != next.session) {
            mutableState.value = current.copy(puzzleReplacement = null, replacingPuzzle = true)
        }
        try {
            save(checkNotNull(next.game))
            pendingSave = null
            mutableState.value = next
        } catch (_: IOException) {
            pendingSave = next
            mutableState.value = mutableState.value.copy(storageError = true)
        }
    }

    override fun onCleared() {
        actions.close()
    }
}

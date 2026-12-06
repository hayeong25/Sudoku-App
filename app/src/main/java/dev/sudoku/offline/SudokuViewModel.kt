package dev.sudoku.offline

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import java.io.IOException
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

internal data class SudokuState(
    val game: SudokuGame? = null,
    val selectedCell: Int? = null,
    val noteMode: Boolean = false,
    val storageError: Boolean = false,
)

internal class SudokuViewModel(
    private val load: suspend () -> SudokuGame,
    private val save: suspend (SudokuGame) -> Unit,
) : ViewModel() {
    private val mutableState = MutableStateFlow(SudokuState())
    private val actions = Channel<suspend () -> Unit>(Channel.UNLIMITED)
    private var pendingSave: SudokuState? = null

    val state = mutableState.asStateFlow()

    init {
        viewModelScope.launch {
            loadGame()
            for (action in actions) action()
        }
    }

    fun select(cell: Int) = change { state, game ->
        if (cell in game.values.indices) state.copy(selectedCell = cell) else state
    }

    fun digit(digit: Int) = change { state, game ->
        val cell = state.selectedCell
        if (cell == null || game.isComplete) state else state.copy(game = game.input(cell, digit, state.noteMode))
    }

    fun toggleNotes() = change { state, _ -> state.copy(noteMode = !state.noteMode) }

    fun erase() = change { state, game ->
        val cell = state.selectedCell
        if (cell == null || game.isComplete) state else state.copy(game = game.erase(cell))
    }

    fun undo() = change { state, game -> state.copy(game = game.undo()) }

    fun newGame(expected: SudokuGame) = change { state, game ->
        if (game != expected) return@change state
        val ids = SudokuPuzzles.ids
        val nextId = ids[(ids.indexOf(game.puzzleId) + 1) % ids.size]
        SudokuState(game = SudokuPuzzles.newGame(nextId))
    }

    fun retry() {
        actions.trySend {
            if (mutableState.value.storageError) {
                val pending = pendingSave
                if (pending == null) loadGame() else saveGame(pending)
            }
        }
    }

    private fun change(update: (SudokuState, SudokuGame) -> SudokuState) {
        actions.trySend {
            val current = mutableState.value
            val game = current.game
            if (game != null && !current.storageError) {
                val next = update(current, game)
                if (next.game == game) mutableState.value = next else saveGame(next)
            }
        }
    }

    private suspend fun loadGame() {
        try {
            mutableState.value = SudokuState(game = load())
        } catch (_: IOException) {
            mutableState.value = SudokuState(storageError = true)
        }
    }

    private suspend fun saveGame(next: SudokuState) {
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

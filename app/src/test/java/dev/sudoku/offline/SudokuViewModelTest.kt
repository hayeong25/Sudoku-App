package dev.sudoku.offline

import androidx.lifecycle.viewModelScope
import java.io.IOException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancel
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class SudokuViewModelTest {
    @Test
    fun unreadableSaveRequiresExplicitResetAndReadErrorsCannotResetIt() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val resets = mutableListOf<SudokuGame>()
        var failure: IOException = IOException("temporary read failure")
        val model = SudokuViewModel(
            load = { throw failure },
            save = { error("Read error must not write progress") },
            reset = { resets.add(it) },
        )
        try {
            runCurrent()
            model.resetUnreadable()
            runCurrent()
            assertTrue(resets.isEmpty())
            assertFalse(model.state.value.unreadableSave)

            failure = UnreadableSaveException()
            model.retry()
            runCurrent()
            assertTrue(model.state.value.unreadableSave)
            assertNull(model.state.value.game)
            assertTrue(resets.isEmpty())

            model.resetUnreadable()
            advanceUntilIdle()
            assertEquals(listOf(SudokuPuzzles.newGame()), resets)
            assertEquals(resets.single(), model.state.value.game)
            assertFalse(model.state.value.storageError)
        } finally {
            model.viewModelScope.cancel()
            Dispatchers.resetMain()
        }
    }

    @Test
    fun controlsFromAnOldScreenCannotChangeTheNewPuzzle() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val original = SudokuPuzzles.newGame()
        val next = SudokuPuzzles.newGame(SudokuPuzzles.ids[1])
        val blank = next.givens.indexOf(0)
        val releaseWrite = CompletableDeferred<Unit>()
        val writes = mutableListOf<SudokuGame>()
        val model = SudokuViewModel({ original }, {
            releaseWrite.await()
            writes.add(it)
        })
        try {
            runCurrent()
            val oldSession = model.state.value.session
            model.newGame(original, oldSession)
            runCurrent()
            model.select(blank, oldSession)
            model.toggleNotes(oldSession)
            model.digit(8, oldSession)
            releaseWrite.complete(Unit)
            advanceUntilIdle()

            assertEquals(listOf(next), writes)
            assertNull(model.state.value.selectedCell)
            assertFalse(model.state.value.noteMode)
            val currentSession = model.state.value.session
            model.select(blank, currentSession)
            model.digit(8, currentSession)
            advanceUntilIdle()
            assertEquals(next.input(blank, 8, false), model.state.value.game)
        } finally {
            model.viewModelScope.cancel()
            Dispatchers.resetMain()
        }
    }

    @Test
    fun aNewGameActionCannotDiscardAnEditThatItsScreenHasNotShown() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val original = SudokuPuzzles.newGame()
        val blank = original.givens.indexOf(0)
        val writes = mutableListOf<SudokuGame>()
        val releaseWrite = CompletableDeferred<Unit>()
        val model = SudokuViewModel({ original }, {
            releaseWrite.await()
            writes.add(it)
        })
        try {
            runCurrent()
            model.select(blank)
            model.digit(3)
            runCurrent()
            model.newGame(original)
            releaseWrite.complete(Unit)
            advanceUntilIdle()

            val edited = original.input(blank, 3, false)
            assertEquals(listOf(edited), writes)
            assertEquals(edited, model.state.value.game)
        } finally {
            model.viewModelScope.cancel()
            Dispatchers.resetMain()
        }
    }

    @Test
    fun queuedDigitAndEraseCannotChangeAJustCompletedGame() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val initial = SudokuPuzzles.newGame()
        val blank = initial.givens.indexOf(0)
        val solution = "451876932678293154923514786395741268216385479847962513162437895539128647784659321"
        val almostComplete = initial.copy(values = solution.mapIndexed { cell, value ->
            if (cell == blank) 0 else value - '0'
        })
        val writes = mutableListOf<SudokuGame>()
        val releaseWrite = CompletableDeferred<Unit>()
        val model = SudokuViewModel({ almostComplete }, {
            releaseWrite.await()
            writes.add(it)
        })
        try {
            runCurrent()
            model.select(blank)
            model.digit(solution[blank] - '0')
            runCurrent()
            model.digit(2)
            model.erase()
            releaseWrite.complete(Unit)
            advanceUntilIdle()

            assertEquals(1, writes.size)
            assertTrue(model.state.value.game?.isComplete == true)
            model.undo()
            advanceUntilIdle()
            assertEquals(almostComplete, model.state.value.game)
        } finally {
            model.viewModelScope.cancel()
            Dispatchers.resetMain()
        }
    }

    @Test
    fun serializesRapidSelectionAndEditsBeforePublishingThem() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        try {
            val original = SudokuPuzzles.newGame()
            val blanks = original.givens.indices.filter { original.givens[it] == 0 }
            val saves = mutableListOf<SudokuGame>()
            val model = SudokuViewModel({ original }, { saves.add(it) })
            advanceUntilIdle()

            model.select(blanks[0])
            model.digit(2)
            model.select(blanks[1])
            model.digit(4)
            advanceUntilIdle()

            val first = original.input(blanks[0], 2, false)
            val second = first.input(blanks[1], 4, false)
            assertEquals(listOf(first, second), saves)
            assertEquals(second, model.state.value.game)
        } finally {
            Dispatchers.resetMain()
        }
    }

    @Test
    fun retainsInputWhenSaveFailsAndRetriesTheSameChange() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        try {
            val original = SudokuPuzzles.newGame()
            val blank = original.givens.indexOf(0)
            var writeFails = true
            val model = SudokuViewModel({ original }, {
                if (writeFails) throw IOException("disk full")
            })
            advanceUntilIdle()
            model.select(blank)
            model.digit(3)
            advanceUntilIdle()

            assertEquals(original, model.state.value.game)
            assertTrue(model.state.value.storageError)

            writeFails = false
            model.retry()
            advanceUntilIdle()

            assertEquals(original.input(blank, 3, false), model.state.value.game)
            assertFalse(model.state.value.storageError)
        } finally {
            Dispatchers.resetMain()
        }
    }

    @Test
    fun retriesReadFailureWithoutExposingANewGameOverSavedProgress() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        try {
            val saved = SudokuPuzzles.newGame().let { it.input(it.givens.indexOf(0), 5, false) }
            var readFails = true
            val model = SudokuViewModel({
                if (readFails) throw IOException("unavailable")
                saved
            }, { error("Read recovery must not write") })
            advanceUntilIdle()
            assertNull(model.state.value.game)
            assertTrue(model.state.value.storageError)

            readFails = false
            model.retry()
            advanceUntilIdle()

            assertEquals(saved, model.state.value.game)
            assertFalse(model.state.value.storageError)
        } finally {
            Dispatchers.resetMain()
        }
    }
}

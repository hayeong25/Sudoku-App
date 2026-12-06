package dev.sudoku.offline

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class GameSnapshotTest {
    @Test
    fun keepsVersionOnePuzzleAndProgressReadable() {
        val storedDigits = "400806930070090004000504086095040268000380479047960013162437800030020007700609000"
        val storedNotes = List(81) { if (it == 1) 32 else 0 }.joinToString(",")
        val snapshot = "1|puzzle-001|$storedDigits|$storedNotes|0:0:0,1:0:0"
        val restored = requireNotNull(decodeGame(snapshot))

        assertEquals(
            "000806930070090004000504086095040268000380479047960013162437800030020007700609000",
            restored.givens.joinToString(""),
        )
        assertEquals(4, restored.values[0])
        assertEquals(32, restored.notes[1])
        assertEquals(snapshot, encodeGame(restored))
    }

    @Test
    fun preservesEntriesNotesAndUndoAcrossRestarts() {
        val game = SudokuPuzzles.newGame()
        val blanks = game.givens.indices.filter { game.givens[it] == 0 }
        val changed = game.input(blanks[0], 3, true).input(blanks[1], 8, false)

        val restored = decodeGame(encodeGame(changed))

        assertEquals(changed, restored)
        assertEquals(changed.undo(), restored?.undo())
    }

    @Test
    fun rejectsUnknownVersionPuzzleAndTruncatedSnapshots() {
        val game = SudokuPuzzles.newGame()
        val snapshot = encodeGame(game)

        assertNull(decodeGame(snapshot.replaceBefore('|', "999")))
        assertNull(decodeGame(snapshot.replace("|${game.puzzleId}|", "|missing|")))
        assertNull(decodeGame(snapshot.substringBeforeLast('|')))
    }

    @Test
    fun rejectsEditedGivensAndHistoryThatCouldUndoIntoAGiven() {
        val game = SudokuPuzzles.newGame()
        val given = game.givens.indexOfFirst { it != 0 }
        val edited = game.values.toMutableList().apply { this[given] = 0 }

        assertNull(decodeGame(encodeGame(game.copy(values = edited))))
        assertNull(decodeGame(encodeGame(game.copy(history = listOf(SudokuMove(given, 0, 0))))))
    }

    @Test
    fun rejectsNotesOutsideTheSudokuDigits() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val invalidNotes = game.notes.toMutableList().apply { this[blank] = 1 shl 10 }

        assertNull(decodeGame(encodeGame(game.copy(notes = invalidNotes))))
    }
}

package dev.sudoku.offline

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class SudokuGameTest {
    @Test
    fun publishedPuzzleIdsAndGivensCannotBeChangedThroughOneGame() {
        val original = SudokuPuzzles.newGame()
        val firstGiven = original.givens.first()
        val firstId = original.puzzleId

        runCatching { (original.givens as MutableList<Int>)[0] = 10 }
        runCatching { (SudokuPuzzles.ids as MutableList<String>)[0] = "invalid" }

        val reopened = SudokuPuzzles.newGame()
        assertEquals(firstId, reopened.puzzleId)
        assertEquals(firstGiven, reopened.givens.first())
        assertTrue(reopened.conflicts.isEmpty())
    }

    @Test
    fun bundledPuzzlesHaveDistinctStartsAndUniqueSolutions() {
        assertEquals(303, SudokuPuzzles.ids.size)
        assertEquals(SudokuPuzzles.ids.size, SudokuPuzzles.ids.distinct().size)
        val starts = SudokuPuzzles.ids.map { SudokuPuzzles.newGame(it).givens }
        assertEquals(starts.size, starts.distinct().size)

        for (id in SudokuPuzzles.ids) {
            val game = SudokuPuzzles.newGame(id)
            assertEquals(81, game.givens.size)
            assertTrue(game.givens.all { it in 0..9 })
            assertTrue(game.givens.any { it == 0 })
            assertEquals(game.givens, game.values)
            assertEquals(List(81) { 0 }, game.notes)
            assertTrue(game.conflicts.isEmpty())
            assertEquals(id, 1, solutions(game.givens, limit = 2).size)
        }
    }

    @Test
    fun eachDifficultyCyclesThroughOneHundredDifferentPuzzles() {
        for (difficulty in SudokuDifficulty.entries) {
            val first = SudokuPuzzles.nextId(difficulty, "puzzle-001")
            val played = generateSequence(first) { SudokuPuzzles.nextId(difficulty, it) }.take(100).toList()
            assertEquals(100, played.distinct().size)
            assertTrue(played.all { it.startsWith("${difficulty.idPrefix}-") && it in SudokuPuzzles.ids })
            assertEquals(first, SudokuPuzzles.nextId(difficulty, played.last()))
        }
    }

    @Test
    fun fixedCellsAndInvalidInputAreNoOps() {
        val game = SudokuPuzzles.newGame()
        val given = game.givens.indexOfFirst { it != 0 }
        val empty = game.givens.indexOf(0)

        assertSame(game, game.input(given, 3, noteMode = false))
        assertSame(game, game.input(given, 3, noteMode = true))
        assertSame(game, game.erase(given))
        assertSame(game, game.input(-1, 3, noteMode = false))
        assertSame(game, game.input(81, 3, noteMode = false))
        assertSame(game, game.input(empty, 0, noteMode = false))
        assertSame(game, game.input(empty, 10, noteMode = true))
        assertSame(game, game.erase(81))
        assertSame(game, game.erase(empty))
        assertSame(game, game.undo())
    }

    @Test
    fun togglesNotesAndUndoRestoresThePreviousCellState() {
        val game = SudokuPuzzles.newGame()
        val cell = game.givens.indexOf(0)
        val note = game.input(cell, 2, noteMode = true)
        val twoNotes = note.input(cell, 9, noteMode = true)
        assertEquals(0, twoNotes.values[cell])
        assertEquals((1 shl 2) or (1 shl 9), twoNotes.notes[cell])
        assertEquals(1 shl 9, twoNotes.input(cell, 2, noteMode = true).notes[cell])

        val filled = twoNotes.input(cell, 4, noteMode = false)
        assertEquals(4, filled.values[cell])
        assertEquals(0, filled.notes[cell])
        assertSame(filled, filled.input(cell, 4, noteMode = false))
        assertSame(filled, filled.input(cell, 2, noteMode = true))
        assertEquals(twoNotes, filled.undo())

        val erased = filled.erase(cell)
        assertEquals(0, erased.values[cell])
        assertEquals(filled, erased.undo())
        assertEquals(0, twoNotes.erase(cell).notes[cell])
        assertEquals(game, twoNotes.undo().undo())
    }

    @Test
    fun reportsBothSidesOfConflictsInEachUnit() {
        val game = SudokuGame("test", List(81) { 0 }, List(81) { 0 }, List(81) { 0 })
        for (cell in listOf(4, 36, 10)) {
            val conflict = game.input(0, 7, false).input(cell, 7, false)
            assertEquals(setOf(0, cell), conflict.conflicts)
            assertFalse(conflict.isComplete)
            assertTrue(conflict.erase(cell).conflicts.isEmpty())
        }

        assertTrue(game.input(0, 7, false).input(40, 7, false).conflicts.isEmpty())
    }

    @Test
    fun requiresEveryCellAndNoConflictsToComplete() {
        val game = SudokuPuzzles.newGame()
        val solution = solutions(game.givens, limit = 1).single()
        val blanks = game.givens.indices.filter { game.givens[it] == 0 }
        val lastCell = blanks.last()
        val almost = blanks.dropLast(1).fold(game) { state, cell ->
            state.input(cell, solution[cell], noteMode = false)
        }
        assertFalse(almost.isComplete)

        val wrongDigit = solution[lastCell] % 9 + 1
        val wrong = almost.input(lastCell, wrongDigit, noteMode = false)
        assertTrue(wrong.values.all { it != 0 })
        assertTrue(lastCell in wrong.conflicts)
        assertFalse(wrong.isComplete)

        val solved = wrong.input(lastCell, solution[lastCell], noteMode = false)
        assertTrue(solved.isComplete)
        assertEquals(solution, solved.values)
        assertSame(solved, solved.input(lastCell, wrongDigit, noteMode = false))
        assertSame(solved, solved.erase(lastCell))
        assertEquals(wrong, solved.undo())
        assertFalse(solved.undo().isComplete)
    }

    @Test
    fun capsUndoHistoryWithoutLosingTheLatestMove() {
        val game = SudokuPuzzles.newGame()
        val cell = game.givens.indexOf(0)
        val edited = (0 until 250).fold(game) { state, move ->
            state.input(cell, move % 2 + 1, noteMode = false)
        }

        assertEquals(200, edited.history.size)
        assertNotEquals(edited.values[cell], edited.undo().values[cell])
    }

    private fun solutions(start: List<Int>, limit: Int): List<List<Int>> {
        val board = start.toIntArray()
        val results = mutableListOf<List<Int>>()

        fun allowed(cell: Int, digit: Int): Boolean {
            val row = cell / 9
            val column = cell % 9
            val box = row / 3 * 27 + column / 3 * 3
            return (0..8).none { offset ->
                board[row * 9 + offset] == digit ||
                    board[offset * 9 + column] == digit ||
                    board[box + offset / 3 * 9 + offset % 3] == digit
            }
        }

        fun search() {
            val cell = board.indexOfFirst { it == 0 }
            if (cell == -1) {
                results += board.toList()
                return
            }

            for (digit in 1..9) {
                if (allowed(cell, digit)) {
                    board[cell] = digit
                    search()
                    board[cell] = 0
                    if (results.size >= limit) return
                }
            }
        }

        search()
        return results
    }
}

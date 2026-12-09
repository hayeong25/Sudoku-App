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
        assertEquals(restored, decodeGame(encodeGame(restored)))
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
    fun detectsChangesThatWouldTurnUndoIntoAnInventedEntry() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val erased = game.input(blank, 4, false).erase(blank)
        val snapshot = encodeGame(erased)
        val changed = snapshot.replace("$blank:4:0", "$blank:5:0")

        assertEquals("2", snapshot.substringBefore('|'))
        assertEquals(erased, decodeGame(snapshot))
        val recovered = requireNotNull(decodeGame(changed))
        assertEquals(erased.copy(history = emptyList(), historyWasDamaged = true), recovered)
        assertEquals(recovered, recovered.undo())
        val edited = recovered.input(blank, 2, false)
        assertEquals(true, edited.historyWasDamaged)
        assertEquals(edited.copy(historyWasDamaged = false), decodeGame(encodeGame(edited)))
    }

    @Test
    fun rejectsChangedProgressEvenIfTheGridRemainsValid() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val edited = game.input(blank, 4, false)
        val cells = edited.values.joinToString("")
        val changedCells = cells.replaceRange(blank, blank + 1, "5")

        assertNull(decodeGame(encodeGame(edited).replace(cells, changedCells)))
    }

    @Test
    fun preservesVerifiedV2ProgressWhenOnlyUndoExceedsTheSizeLimit() {
        val game = SudokuPuzzles.newGame()
        val cells = game.givens.indices.filter { game.givens[it] == 0 }
        val edited = game.input(cells[0], 4, false).input(cells[1], 6, true)
        val damagedTail = ",0:0:0".repeat(1000)
        val oversizedHistory = encodeGame(edited) + damagedTail
        val oversizedWithChangedBoard = oversizedHistory.replaceFirst(
            edited.values.joinToString(""),
            game.givens.joinToString(""),
        )

        assertEquals(edited.copy(history = emptyList(), historyWasDamaged = true), decodeGame(oversizedHistory))
        assertNull(decodeGame(oversizedWithChangedBoard))
        assertNull(decodeGame(legacySnapshot(edited) + damagedTail))
    }

    @Test
    fun dropsAnImpossibleLegacyNoteTransitionWithoutChangingTheBoard() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val notes = List(81) { if (it == blank) (1 shl 3) or (1 shl 5) else 0 }
        val snapshot = "1|${game.puzzleId}|${game.givens.joinToString("")}|${notes.joinToString(",")}|$blank:0:0"

        assertEquals(game.copy(notes = notes, historyWasDamaged = true), decodeGame(snapshot))
    }

    @Test
    fun damagedLegacyUndoFieldSeparatorDoesNotBlockValidBoardAndNotes() {
        val original = SudokuPuzzles.newGame()
        val cells = original.givens.indices.filter { original.givens[it] == 0 }
        val edited = original.input(cells[0], 6, false).input(cells[1], 3, true)
        val historyWithUnexpectedSeparator = legacySnapshot(edited) + "|:"

        val recovered = requireNotNull(decodeGame(historyWithUnexpectedSeparator))

        assertEquals(edited.copy(history = emptyList(), historyWasDamaged = true), recovered)
        assertEquals(recovered, recovered.undo())
        assertEquals(recovered.copy(historyWasDamaged = false), decodeGame(encodeGame(recovered)))
    }

    @Test
    fun anUndoHistoryCannotRecordAnEditMadeAfterTheBoardWasSolved() {
        val initial = SudokuPuzzles.newGame()
        val solution = "451876932678293154923514786395741268216385479847962513162437895539128647784659321"
        val blanks = initial.givens.indices.filter { initial.givens[it] == 0 }
        val solved = blanks.fold(initial) { board, cell -> board.input(cell, solution[cell] - '0', false) }
        val cleared = blanks.first()
        val impossible = solved.copy(
            values = solved.values.toMutableList().apply { this[cleared] = 0 },
            history = solved.history + SudokuMove(cleared, solved.values[cleared], 0),
        )
        val recovery = impossible.copy(history = emptyList(), historyWasDamaged = true)

        assertEquals(solved, decodeGame(legacySnapshot(solved)))
        assertEquals(solved, decodeGame(encodeGame(solved)))
        assertEquals(recovery, decodeGame(legacySnapshot(impossible)))
        assertEquals(recovery, decodeGame(encodeGame(impossible)))
    }

    @Test
    fun anUnverifiableShortLegacyHistoryCannotIntroduceANine() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val snapshot = legacySnapshot(game.copy(history = listOf(SudokuMove(blank, 9, 0))))

        val restored = requireNotNull(decodeGame(snapshot))

        assertEquals(game.copy(historyWasDamaged = true), restored)
        assertEquals(restored, restored.undo())
    }

    @Test
    fun protectsProgressAndNotesWhenLegacyUndoAfterTruncationIsUnverifiable() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val noteCell = game.givens.indices.first { it != blank && game.givens[it] == 0 }
        var edited = game.input(blank, 4, false).input(noteCell, 6, true)
        repeat(SUDOKU_HISTORY_LIMIT) { index ->
            edited = edited.input(blank, if (index % 2 == 0) 5 else 6, false)
        }
        repeat(SUDOKU_HISTORY_LIMIT - 1) { edited = edited.undo() }

        assertEquals(1, edited.history.size)
        assertEquals(4, edited.undo().values[blank])
        val recovered = requireNotNull(decodeGame(legacySnapshot(edited)))
        assertEquals(edited.copy(history = emptyList(), historyWasDamaged = true), recovered)
        assertEquals(edited, decodeGame(encodeGame(edited)))
    }

    @Test
    fun preservesFullLegacyHistoryEvenWhenItsEarliestMoveWasTruncated() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        var edited = game.input(blank, 4, false)
        repeat(SUDOKU_HISTORY_LIMIT) { index ->
            edited = edited.input(blank, if (index % 2 == 0) 5 else 6, false)
        }

        assertEquals(SUDOKU_HISTORY_LIMIT, edited.history.size)
        assertEquals(edited, decodeGame(legacySnapshot(edited)))
    }

    @Test
    fun rejectsUnknownVersionPuzzleAndTruncatedSnapshots() {
        val game = SudokuPuzzles.newGame()
        val snapshot = encodeGame(game)

        assertNull(decodeGame(snapshot.replaceBefore('|', "999")))
        assertNull(decodeGame(snapshot.replace("|${game.puzzleId}|", "|missing|")))
        assertNull(decodeGame(snapshot.split('|').take(4).joinToString("|")))
        assertEquals(game.copy(historyWasDamaged = true), decodeGame(snapshot.substringBeforeLast('|')))
    }

    @Test
    fun rejectsEditedGivensAndHistoryThatCouldUndoIntoAGiven() {
        val game = SudokuPuzzles.newGame()
        val given = game.givens.indexOfFirst { it != 0 }
        val edited = game.values.toMutableList().apply { this[given] = 0 }

        assertNull(decodeGame(encodeGame(game.copy(values = edited))))
        val invalidHistory = game.copy(history = listOf(SudokuMove(given, 0, 0)))
        assertEquals(game.copy(historyWasDamaged = true), decodeGame(encodeGame(invalidHistory)))
    }

    @Test
    fun rejectsNotesOutsideTheSudokuDigits() {
        val game = SudokuPuzzles.newGame()
        val blank = game.givens.indexOf(0)
        val invalidNotes = game.notes.toMutableList().apply { this[blank] = 1 shl 10 }

        assertNull(decodeGame(encodeGame(game.copy(notes = invalidNotes))))
    }

    private fun legacySnapshot(game: SudokuGame): String = listOf(
        "1",
        game.puzzleId,
        game.values.joinToString(""),
        game.notes.joinToString(","),
        game.history.joinToString(",") { "${it.cell}:${it.value}:${it.notes}" },
    ).joinToString("|")
}

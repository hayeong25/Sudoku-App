package dev.sudoku.offline

import java.util.Collections

internal const val SUDOKU_HISTORY_LIMIT = 200

data class SudokuMove(val cell: Int, val value: Int, val notes: Int)

data class SudokuGame(
    val puzzleId: String,
    val givens: List<Int>,
    val values: List<Int>,
    val notes: List<Int>,
    val history: List<SudokuMove> = emptyList(),
    val historyWasDamaged: Boolean = false,
) {
    val conflicts: Set<Int>
        get() = buildSet {
            for (unit in units) {
                val seen = IntArray(10) { -1 }
                for (cell in unit) {
                    val digit = values[cell]
                    if (digit == 0) continue
                    val prior = seen[digit]
                    if (prior >= 0) {
                        add(prior)
                        add(cell)
                    }
                    seen[digit] = cell
                }
            }
        }

    val isComplete: Boolean
        get() = values.none { it == 0 } && conflicts.isEmpty()

    val hasProgress: Boolean
        get() = history.isNotEmpty() || values != givens || notes.any { it != 0 }

    fun input(cell: Int, digit: Int, noteMode: Boolean): SudokuGame {
        if (!canEdit(cell) || digit !in 1..9) return this
        if (!noteMode) return edit(cell, value = digit, noteMask = 0)
        if (values[cell] != 0) return this
        return edit(cell, value = 0, noteMask = notes[cell] xor (1 shl digit))
    }

    fun erase(cell: Int): SudokuGame {
        if (!canEdit(cell)) return this
        return edit(cell, value = 0, noteMask = 0)
    }

    fun undo(): SudokuGame {
        val move = history.lastOrNull() ?: return this
        return withCell(move.cell, move.value, move.notes, history.dropLast(1))
    }

    private fun canEdit(cell: Int): Boolean = cell in givens.indices && givens[cell] == 0 && !isComplete

    private fun edit(cell: Int, value: Int, noteMask: Int): SudokuGame {
        if (values[cell] == value && notes[cell] == noteMask) return this
        val previous = SudokuMove(cell, values[cell], notes[cell])
        val updatedHistory = (history + previous).takeLast(SUDOKU_HISTORY_LIMIT)
        return withCell(cell, value, noteMask, updatedHistory)
    }

    private fun withCell(
        cell: Int,
        value: Int,
        noteMask: Int,
        updatedHistory: List<SudokuMove>,
    ): SudokuGame = copy(
        values = values.toMutableList().apply { this[cell] = value },
        notes = notes.toMutableList().apply { this[cell] = noteMask },
        history = updatedHistory,
    )

    private companion object {
        val units: List<List<Int>> = buildList {
            for (unit in 0..8) {
                add(List(9) { column -> unit * 9 + column })
                add(List(9) { row -> row * 9 + unit })
                add(List(9) { offset -> unit / 3 * 27 + unit % 3 * 3 + offset / 3 * 9 + offset % 3 })
            }
        }
    }
}

internal enum class SudokuDifficulty(val idPrefix: String) {
    EASY("easy"),
    MEDIUM("medium"),
    HARD("hard"),
}

object SudokuPuzzles {
    private val legacyPuzzles = mapOf(
        "puzzle-001" to (
            "000806930" +
            "070090004" +
            "000504086" +
            "095040268" +
            "000380479" +
            "047960013" +
            "162437800" +
            "030020007" +
            "700609000"
        ),
        "puzzle-002" to (
            "800152067" +
            "705304000" +
            "003000048" +
            "150200900" +
            "902000410" +
            "000901025" +
            "301820050" +
            "609500000" +
            "070009632"
        ),
        "puzzle-003" to (
            "700056020" +
            "000824109" +
            "020001805" +
            "000080006" +
            "060209050" +
            "080615200" +
            "809060000" +
            "502703600" +
            "070000032"
        ),
    )

    private val idsByDifficulty = SudokuDifficulty.entries.associateWith { difficulty ->
        List(100) { index -> "${difficulty.idPrefix}-${(index + 1).toString().padStart(3, '0')}" }
    }
    private val puzzles = buildMap {
        putAll(legacyPuzzles)
        for ((difficulty, ids) in idsByDifficulty) {
            val grids = puzzleCatalog.getValue(difficulty)
            check(grids.size == ids.size)
            ids.forEachIndexed { index, id -> put(id, grids[index]) }
        }
    }.mapValues { (_, digits) -> Collections.unmodifiableList(digits.map(Char::digitToInt)) }
    val ids: List<String> = Collections.unmodifiableList(puzzles.keys.toList())

    internal fun nextId(difficulty: SudokuDifficulty, currentId: String): String {
        val options = idsByDifficulty.getValue(difficulty)
        val currentIndex = options.indexOf(currentId)
        return if (currentIndex < 0) options.random() else options[(currentIndex + 1) % options.size]
    }

    fun newGame(puzzleId: String = ids.first()): SudokuGame {
        val givens = puzzles.getValue(puzzleId)
        return SudokuGame(puzzleId, givens, givens, List(81) { 0 })
    }
}

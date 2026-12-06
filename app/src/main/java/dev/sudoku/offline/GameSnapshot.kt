package dev.sudoku.offline

internal fun encodeGame(game: SudokuGame): String = listOf(
    "1",
    game.puzzleId,
    game.values.joinToString(""),
    game.notes.joinToString(","),
    game.history.joinToString(",") { "${it.cell}:${it.value}:${it.notes}" },
).joinToString("|")

internal fun decodeGame(snapshot: String): SudokuGame? {
    if (snapshot.length > 4096) return null
    val parts = snapshot.split('|', limit = 6)
    if (parts.size != 5 || parts[0] != "1" || parts[1] !in SudokuPuzzles.ids) return null

    val game = SudokuPuzzles.newGame(parts[1])
    val grid = parts[2]
    if (grid.length != game.givens.size || grid.any { it !in '0'..'9' }) return null
    val values = grid.map { it - '0' }
    val notes = parts[3].split(',').map { it.toIntOrNull() ?: return null }
    if (notes.size != values.size) return null
    for (cell in values.indices) {
        val given = game.givens[cell]
        if (given != 0 && values[cell] != given) return null
        if (!validCellState(values[cell], notes[cell])) return null
    }

    val history = if (parts[4].isEmpty()) {
        emptyList()
    } else {
        val records = parts[4].split(',', limit = SUDOKU_HISTORY_LIMIT + 1)
        if (records.size > SUDOKU_HISTORY_LIMIT) return null
        records.map { record ->
            val fields = record.split(':', limit = 4)
            if (fields.size != 3) return null
            val cell = fields[0].toIntOrNull() ?: return null
            val value = fields[1].toIntOrNull() ?: return null
            val noteMask = fields[2].toIntOrNull() ?: return null
            if (cell !in values.indices || game.givens[cell] != 0) return null
            if (!validCellState(value, noteMask)) return null
            SudokuMove(cell, value, noteMask)
        }
    }
    return game.copy(values = values, notes = notes, history = history)
}

private fun validCellState(value: Int, notes: Int): Boolean =
    value in 0..9 && notes in 0..1022 && notes % 2 == 0 && (value == 0 || notes == 0)

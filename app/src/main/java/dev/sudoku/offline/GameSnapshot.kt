package dev.sudoku.offline

import java.security.MessageDigest

internal fun encodeGame(game: SudokuGame): String {
    val board = listOf(
        "2",
        game.puzzleId,
        game.values.joinToString(""),
        game.notes.joinToString(","),
    ).joinToString("|")
    val history = game.history.joinToString(",") { "${it.cell}:${it.value}:${it.notes}" }
    return "$board|${checksum(board)}|${checksum("$board|$history")}|$history"
}

internal fun decodeGame(snapshot: String): SudokuGame? {
    val sizeLimit = 4096
    val oversized = snapshot.length > sizeLimit
    if (oversized && !snapshot.startsWith("2|")) return null
    val legacy = snapshot.startsWith("1|")
    val parts = snapshot.take(sizeLimit).split('|', limit = if (legacy) 5 else 7)
    when (parts[0]) {
        "1" -> if (parts.size != 5) return null
        "2" -> if (parts.size < 5) return null
        else -> return null
    }
    if (parts[1] !in SudokuPuzzles.ids) return null
    val board = parts.take(4).joinToString("|")
    if (!legacy && checksum(board) != parts[4]) return null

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

    val restored = game.copy(values = values, notes = notes)
    val history = if (legacy) {
        decodeHistory(parts[4], restored, verifyLegacyStart = true)
    } else if (!oversized) {
        val data = parts.getOrNull(6)
        data?.takeIf { checksum("$board|$it") == parts[5] }
            ?.let { decodeHistory(it, restored) }
    } else {
        null
    }
    return restored.copy(history = history.orEmpty(), historyWasDamaged = history == null)
}

private fun decodeHistory(
    encoded: String,
    game: SudokuGame,
    verifyLegacyStart: Boolean = false,
): List<SudokuMove>? {
    if (encoded.isEmpty()) return emptyList()
    val records = encoded.split(',', limit = SUDOKU_HISTORY_LIMIT + 1)
    if (records.size > SUDOKU_HISTORY_LIMIT) return null
    val moves = records.map { record ->
        val fields = record.split(':', limit = 4)
        if (fields.size != 3) return null
        val cell = fields[0].toIntOrNull() ?: return null
        val value = fields[1].toIntOrNull() ?: return null
        val noteMask = fields[2].toIntOrNull() ?: return null
        if (cell !in game.givens.indices || game.givens[cell] != 0) return null
        if (!validCellState(value, noteMask)) return null
        SudokuMove(cell, value, noteMask)
    }

    val values = game.values.toIntArray()
    val notes = game.notes.toIntArray()
    for (move in moves.asReversed()) {
        val value = values[move.cell]
        val noteMask = notes[move.cell]
        if (value == move.value && noteMask == move.notes) return null
        if (noteMask != 0 && (move.value != 0 || (noteMask xor move.notes).countOneBits() != 1)) return null
        values[move.cell] = move.value
        notes[move.cell] = move.notes
        if (values.none { it == 0 } && game.copy(values = values.asList()).isComplete) return null
    }
    if (verifyLegacyStart && moves.size < SUDOKU_HISTORY_LIMIT &&
        values.indices.any { values[it] != game.givens[it] || notes[it] != 0 }
    ) return null
    return moves
}

private fun validCellState(value: Int, notes: Int): Boolean =
    value in 0..9 && notes in 0..1022 && notes % 2 == 0 && (value == 0 || notes == 0)

private fun checksum(value: String): String {
    val digest = MessageDigest.getInstance("SHA-256").digest(value.toByteArray())
    val hex = "0123456789abcdef"
    return buildString(digest.size * 2) {
        for (byte in digest) {
            append(hex[(byte.toInt() ushr 4) and 15])
            append(hex[byte.toInt() and 15])
        }
    }
}

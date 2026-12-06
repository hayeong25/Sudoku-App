package dev.sudoku.offline

import android.content.Context
import androidx.datastore.core.CorruptionException
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.flow.first

private val permitCorruptionReset = AtomicBoolean(false)

private val Context.sudokuDataStore by preferencesDataStore(
    name = "sudoku_game",
    corruptionHandler = ReplaceFileCorruptionHandler { cause ->
        if (permitCorruptionReset.get()) emptyPreferences() else throw UnreadableSaveException(cause)
    },
)

internal class LocalGameStore(context: Context) {
    private val dataStore = context.applicationContext.sudokuDataStore
    private val snapshotKey = stringPreferencesKey("snapshot")

    suspend fun load(): SudokuGame {
        val snapshot = try {
            dataStore.data.first()[snapshotKey]
        } catch (cause: CorruptionException) {
            throw UnreadableSaveException(cause)
        }
        return if (snapshot == null) SudokuPuzzles.newGame() else decodeGame(snapshot) ?: throw UnreadableSaveException()
    }

    suspend fun save(game: SudokuGame) {
        dataStore.edit { it[snapshotKey] = encodeGame(game) }
    }

    suspend fun reset(game: SudokuGame) {
        permitCorruptionReset.set(true)
        try {
            save(game)
        } finally {
            permitCorruptionReset.set(false)
        }
    }
}

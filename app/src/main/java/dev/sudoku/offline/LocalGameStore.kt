package dev.sudoku.offline

import android.content.Context
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.first

private val Context.sudokuDataStore by preferencesDataStore(
    name = "sudoku_game",
    corruptionHandler = ReplaceFileCorruptionHandler { emptyPreferences() },
)

internal class LocalGameStore(context: Context) {
    private val dataStore = context.applicationContext.sudokuDataStore
    private val snapshotKey = stringPreferencesKey("snapshot")

    suspend fun load(): SudokuGame =
        dataStore.data.first()[snapshotKey]?.let(::decodeGame) ?: SudokuPuzzles.newGame()

    suspend fun save(game: SudokuGame) {
        dataStore.edit { it[snapshotKey] = encodeGame(game) }
    }
}

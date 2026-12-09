package dev.sudoku.offline

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LocalGameStoreTest {
    @Test
    fun wrongTypedSnapshotCanBeRetriedOrExplicitlyReset() = withPreferenceFile { preferences, file ->
        preferences.edit { it[intPreferencesKey("snapshot")] = 42 }
        val store = LocalGameStore(preferences)
        val original = file.readBytes()
        repeat(2) {
            assertTrue(runCatching { store.load() }.exceptionOrNull() is UnreadableSaveException)
            assertArrayEquals(original, file.readBytes())
        }

        val expected = SudokuPuzzles.newGame()
        store.reset(expected)
        assertEquals(expected, store.load())
    }

    @Test
    fun missingSnapshotKeyInANonemptyFileRequiresExplicitReset() = withPreferenceFile { preferences, file ->
        val newGame = SudokuPuzzles.newGame()
        val blank = newGame.givens.indexOf(0)
        val edited = newGame.input(blank, 7, false)
        preferences.edit { it[stringPreferencesKey("snapshoX")] = encodeGame(edited) }
        val store = LocalGameStore(preferences)
        val original = file.readBytes()

        assertTrue(runCatching { store.load() }.exceptionOrNull() is UnreadableSaveException)
        assertArrayEquals(original, file.readBytes())
        store.reset(newGame)
        assertEquals(newGame, store.load())
        assertEquals(setOf(stringPreferencesKey("snapshot")), preferences.data.first().asMap().keys)
    }

    private fun withPreferenceFile(block: suspend (DataStore<Preferences>, File) -> Unit) = runBlocking {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val file = File(context.cacheDir, "sudoku-save-${UUID.randomUUID()}.preferences_pb")
        val job = Job()
        val preferences = PreferenceDataStoreFactory.create(
            scope = CoroutineScope(Dispatchers.IO + job),
            produceFile = { file },
        )
        try {
            block(preferences, file)
        } finally {
            job.cancelAndJoin()
            file.delete()
        }
    }
}

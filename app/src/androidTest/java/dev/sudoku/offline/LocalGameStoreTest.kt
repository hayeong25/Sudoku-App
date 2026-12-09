package dev.sudoku.offline

import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.util.UUID
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class LocalGameStoreTest {
    @Test
    fun wrongTypedSnapshotCanBeRetriedOrExplicitlyReset() = runBlocking {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val file = File(context.cacheDir, "wrong-snapshot-${UUID.randomUUID()}.preferences_pb")
        val job = Job()
        val preferences = PreferenceDataStoreFactory.create(
            scope = CoroutineScope(Dispatchers.IO + job),
            produceFile = { file },
        )
        val store = LocalGameStore(preferences)
        try {
            preferences.edit { it[intPreferencesKey("snapshot")] = 42 }
            val original = file.readBytes()
            repeat(2) {
                assertTrue(runCatching { store.load() }.exceptionOrNull() is UnreadableSaveException)
                assertArrayEquals(original, file.readBytes())
            }

            val expected = SudokuPuzzles.newGame()
            store.reset(expected)
            assertEquals(expected, store.load())
        } finally {
            job.cancelAndJoin()
            file.delete()
        }
    }
}

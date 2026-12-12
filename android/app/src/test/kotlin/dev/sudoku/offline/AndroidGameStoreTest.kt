package dev.sudoku.offline

import androidx.datastore.core.DataStore
import androidx.datastore.core.okio.OkioStorage
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.PreferencesSerializer
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import okio.FileSystem
import okio.Path.Companion.toOkioPath
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class AndroidGameStoreTest {
    @get:Rule
    val temporary = TemporaryFolder()

    @Test
    fun profileReadsDistinguishMissingTextAndInvalidTypes() {
        assertNull(mapOf("other" to 42).storedProfile())
        assertEquals("{invalid", mapOf("profile" to "{invalid").storedProfile())
        assertThrows(UnreadableSaveException::class.java) {
            mapOf("profile" to 42).storedProfile()
        }
    }

    @Test
    fun absentFileReturnsNullAndWritesUseTheLegacyKey() = withStore { store, data, _ ->
        assertNull(store.readSnapshot())
        store.writeSnapshot("1|legacy")
        assertEquals("1|legacy", store.readSnapshot())
        assertEquals(
            mapOf(Pair(stringPreferencesKey("snapshot"), "1|legacy")),
            data.data.first().asMap(),
        )
    }

    @Test
    fun wrongTypeDoesNotBecomeMissingOrGetOverwritten() = withStore { store, data, file ->
        data.edit { it[intPreferencesKey("snapshot")] = 42 }
        val original = file.readBytes()

        assertTrue(runCatching { store.readSnapshot() }.exceptionOrNull() is UnreadableSaveException)
        assertTrue(runCatching { store.writeSnapshot("new") }.exceptionOrNull() is UnreadableSaveException)
        assertArrayEquals(original, file.readBytes())
    }

    @Test
    fun aMissingKeyInNonemptyPreferencesRequiresExplicitReset() = withStore { store, data, _ ->
        data.edit { it[stringPreferencesKey("other")] = "keep" }

        assertTrue(runCatching { store.readSnapshot() }.exceptionOrNull() is UnreadableSaveException)
        store.resetSnapshot("replacement")
        assertEquals(
            mapOf(Pair(stringPreferencesKey("snapshot"), "replacement")),
            data.data.first().asMap(),
        )
    }

    @Test
    fun corruptBytesSurviveReadsAndWritesUntilExplicitReset() {
        val invalid = byteArrayOf(0x80.toByte())
        withStore(invalid) { store, _, file ->
            repeat(2) {
                assertTrue(runCatching { store.readSnapshot() }.exceptionOrNull() is UnreadableSaveException)
                assertArrayEquals(invalid, file.readBytes())
            }
            assertTrue(runCatching { store.writeSnapshot("new") }.exceptionOrNull() is UnreadableSaveException)
            assertArrayEquals(invalid, file.readBytes())
            store.resetSnapshot("replacement")
            assertEquals("replacement", store.readSnapshot())
        }
    }

    private fun withStore(
        initialBytes: ByteArray? = null,
        block: suspend (AndroidGameStore, DataStore<Preferences>, File) -> Unit,
    ) = runBlocking {
        val file = File(temporary.newFolder(), "sudoku_game.preferences_pb")
        if (initialBytes != null) file.writeBytes(initialBytes)
        val job = Job()
        val recovery = SnapshotRecovery()
        val data = PreferenceDataStoreFactory.create(
            // Windows File.renameTo cannot replace an existing file.
            storage = OkioStorage(FileSystem.SYSTEM, PreferencesSerializer) { file.toOkioPath() },
            corruptionHandler = recovery.handler,
            scope = CoroutineScope(Dispatchers.IO + job),
        )
        try {
            block(AndroidGameStore(data, recovery), data, file)
        } finally {
            job.cancelAndJoin()
        }
    }
}

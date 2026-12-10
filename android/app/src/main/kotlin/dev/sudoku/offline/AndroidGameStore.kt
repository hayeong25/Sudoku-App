package dev.sudoku.offline

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.preferencesOf
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import java.io.IOException
import java.util.concurrent.atomic.AtomicReference
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

private val snapshotKey = stringPreferencesKey("snapshot")
private val recovery = SnapshotRecovery()
private val Context.sudokuDataStore by preferencesDataStore(
    name = "sudoku_game",
    corruptionHandler = recovery.handler,
)

internal class UnreadableSaveException(cause: Throwable? = null) : IOException(cause)

internal class SnapshotRecovery {
    val lock = Mutex()
    val replacement = AtomicReference<String?>(null)

    val handler = ReplaceFileCorruptionHandler { cause ->
        val snapshot = replacement.get() ?: throw UnreadableSaveException(cause)
        preferencesOf(snapshotKey to snapshot)
    }
}

internal class AndroidGameStore(
    private val dataStore: DataStore<Preferences>,
    private val recovery: SnapshotRecovery,
) {
    constructor(context: Context) : this(context.applicationContext.sudokuDataStore, recovery)

    suspend fun readSnapshot(): String? = recovery.lock.withLock {
        dataStore.data.first().snapshotOrNull()
    }

    suspend fun writeSnapshot(snapshot: String) {
        recovery.lock.withLock {
            dataStore.edit {
                it.snapshotOrNull()
                it[snapshotKey] = snapshot
            }
        }
    }

    suspend fun resetSnapshot(snapshot: String) {
        recovery.lock.withLock {
            withContext(NonCancellable) {
                recovery.replacement.set(snapshot)
                try {
                    dataStore.edit {
                        it.clear()
                        it[snapshotKey] = snapshot
                    }
                } finally {
                    recovery.replacement.set(null)
                }
            }
        }
    }

    private fun Preferences.snapshotOrNull(): String? {
        val stored = asMap()
        if (stored.isEmpty()) return null
        return stored[snapshotKey] as? String ?: throw UnreadableSaveException()
    }
}

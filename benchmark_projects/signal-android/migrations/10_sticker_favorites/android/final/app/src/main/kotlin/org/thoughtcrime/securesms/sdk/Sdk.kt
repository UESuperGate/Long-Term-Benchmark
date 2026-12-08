/*
 * Platform leaves of the Signal sticker slice. The benchmark backs them with fixtures; production code reaches the
 * database file, the file system, threads, the clock, remote config, account values, the job manager, storage
 * service, message sending and the platform UI only through these interfaces. Do not change this file.
 */
package org.thoughtcrime.securesms.sdk

import java.io.IOException

fun interface Cancellable {
    fun cancel()
}

/** The main-thread looper. `post` runs after the current work; `postDelayed` after the given main-thread time. */
interface MainScheduler {
    fun post(block: () -> Unit)
    fun postDelayed(delayMs: Long, block: () -> Unit): Cancellable
}

/** Background threads (SignalExecutors, Dispatchers.IO/Default). Blocks run off the main thread in submission order. */
interface BackgroundExecutor {
    fun execute(block: () -> Unit)
}

/** `System.currentTimeMillis()`. */
interface WallClock {
    fun currentTimeMillis(): Long
}

/**
 * One table of the app's SQLite database. Rows are column-name maps in row-id order; a column that a row does not
 * contain reads as SQL NULL (the schema default for columns the stored row predates). Rows are updated in place.
 */
interface SqlTable {
    val rows: List<MutableMap<String, Any?>>

    /** Inserts a row and returns its new `_id`. */
    fun insert(values: Map<String, Any?>): Long

    fun delete(row: Map<String, Any?>)
}

/** The app's SQLite database (`sticker_pack`, `sticker`, `attachment`, ...). */
interface SqlDatabase {
    fun table(name: String): SqlTable
}

/** Encrypted files on disk: sticker images and attachment data. */
interface BlobStore {
    /** Writes a new file and returns its absolute path. */
    fun write(data: String): String

    @Throws(IOException::class)
    fun read(path: String): String

    fun delete(path: String)
}

/** Remote config values (`RemoteConfig`). */
interface RemoteConfigValues {
    val internalUser: Boolean
}

/** `SignalStore.account`. */
interface AccountValues {
    val isMultiDevice: Boolean
}

/** A job: its factory key and serialized data. */
interface Job {
    val factoryKey: String
    fun serialize(): Map<String, Any?>
}

interface JobManager {
    fun add(job: Job)
}

/** Storage service sync scheduling (`StorageSyncHelper.scheduleSyncForDataChange`). */
interface StorageService {
    fun scheduleSyncForDataChange()
}

/** Sends a sticker message in the open conversation. */
interface MessageSender {
    fun sendSticker(packId: String, packKey: String, stickerId: Int, emoji: String)
}

/** Platform UI: snackbars (by string resource key) and activities the slice does not port. */
interface PlatformUi {
    fun showSnackbar(message: String, args: List<Any>)
    fun startActivity(activity: String, extras: Map<String, Any?>)
}

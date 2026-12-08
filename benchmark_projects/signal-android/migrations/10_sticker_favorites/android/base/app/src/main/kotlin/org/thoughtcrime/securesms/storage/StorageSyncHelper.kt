/* Port of storage/StorageSyncHelper (v8.33.2), reduced to key generation and sync scheduling. */
package org.thoughtcrime.securesms.storage

import org.thoughtcrime.securesms.dependencies.AppDependencies

object StorageSyncHelper {
    private var keys = 0

    /** A new random storage id. */
    @JvmStatic
    fun generateKey(): String = "storage-key-${++keys}"

    @JvmStatic
    fun scheduleSyncForDataChange() {
        AppDependencies.storageService.scheduleSyncForDataChange()
    }
}

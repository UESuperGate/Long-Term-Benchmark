/* Port of database/SignalDatabase (v8.33.2), reduced to the tables of this slice. */
package org.thoughtcrime.securesms.database

import org.thoughtcrime.securesms.dependencies.AppDependencies

object SignalDatabase {
    @JvmStatic
    val stickers: StickerTables
        get() = StickerTables(AppDependencies.database)

    @JvmStatic
    val attachments: AttachmentTable
        get() = AttachmentTable(AppDependencies.database)
}

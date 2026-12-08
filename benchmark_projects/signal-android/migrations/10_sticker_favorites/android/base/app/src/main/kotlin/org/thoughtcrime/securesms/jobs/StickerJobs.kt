/* Ports of jobs/StickerDownloadJob, jobs/StickerPackDownloadJob and jobs/MultiDeviceStickerPackOperationJob (v8.30.3). */
package org.thoughtcrime.securesms.jobs

import org.thoughtcrime.securesms.sdk.Job

class StickerPackDownloadJob private constructor(
    private val packId: String,
    private val packKey: String,
    private val isReferencePack: Boolean,
    private val notify: Boolean
) : Job {
    override val factoryKey: String = KEY

    override fun serialize(): Map<String, Any?> = mapOf(
        "pack_id" to packId,
        "pack_key" to packKey,
        "reference_pack" to isReferencePack,
        "notify" to notify
    )

    companion object {
        const val KEY = "StickerPackDownloadJob"

        @JvmStatic
        fun forInstall(packId: String, packKey: String, notify: Boolean) = StickerPackDownloadJob(packId, packKey, false, notify)

        @JvmStatic
        fun forReference(packId: String, packKey: String) = StickerPackDownloadJob(packId, packKey, true, false)
    }
}

class MultiDeviceStickerPackOperationJob(
    private val packId: String,
    private val packKey: String,
    private val type: Type
) : Job {
    enum class Type { INSTALL, REMOVE }

    override val factoryKey: String = KEY

    override fun serialize(): Map<String, Any?> = mapOf("pack_id" to packId, "pack_key" to packKey, "type" to type.name)

    companion object {
        const val KEY = "MultiDeviceStickerPackOperationJob"
    }
}

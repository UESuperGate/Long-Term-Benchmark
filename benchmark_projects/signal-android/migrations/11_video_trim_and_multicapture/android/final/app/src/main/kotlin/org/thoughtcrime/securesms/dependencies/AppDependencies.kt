package org.thoughtcrime.securesms.dependencies

import org.thoughtcrime.securesms.sdk.BackgroundExecutor
import org.thoughtcrime.securesms.sdk.BlobStore
import org.thoughtcrime.securesms.sdk.EnvironmentConfig
import org.thoughtcrime.securesms.sdk.MainScheduler
import org.thoughtcrime.securesms.sdk.MediaDecoder
import org.thoughtcrime.securesms.sdk.PlatformUi
import org.thoughtcrime.securesms.sdk.UploadService
import org.thoughtcrime.securesms.sdk.WallClock

class AppDependencyProvider(
    val mainScheduler: MainScheduler,
    val backgroundExecutor: BackgroundExecutor,
    val clock: WallClock,
    val blobStore: BlobStore,
    val mediaDecoder: MediaDecoder,
    val uploadService: UploadService,
    val platformUi: PlatformUi,
    val environmentConfig: EnvironmentConfig
)

object AppDependencies {
    private var provider: AppDependencyProvider? = null

    fun init(provider: AppDependencyProvider) {
        this.provider = provider
    }

    private fun req(): AppDependencyProvider =
        provider ?: error("AppDependencies.init must be called before use")

    val mainScheduler: MainScheduler get() = req().mainScheduler
    val backgroundExecutor: BackgroundExecutor get() = req().backgroundExecutor
    val clock: WallClock get() = req().clock
    val blobStore: BlobStore get() = req().blobStore
    val mediaDecoder: MediaDecoder get() = req().mediaDecoder
    val uploadService: UploadService get() = req().uploadService
    val platformUi: PlatformUi get() = req().platformUi
    val environmentConfig: EnvironmentConfig get() = req().environmentConfig
}

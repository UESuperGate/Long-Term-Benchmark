/*
 * Port of dependencies/AppDependencies (v8.33.2): the application-wide singletons of this slice, set up once by the
 * application over the platform leaves.
 */
package org.thoughtcrime.securesms.dependencies

import org.thoughtcrime.securesms.database.DatabaseObserver
import org.thoughtcrime.securesms.sdk.AccountValues
import org.thoughtcrime.securesms.sdk.BackgroundExecutor
import org.thoughtcrime.securesms.sdk.BlobStore
import org.thoughtcrime.securesms.sdk.JobManager
import org.thoughtcrime.securesms.sdk.MainScheduler
import org.thoughtcrime.securesms.sdk.MessageSender
import org.thoughtcrime.securesms.sdk.PlatformUi
import org.thoughtcrime.securesms.sdk.RemoteConfigValues
import org.thoughtcrime.securesms.sdk.SqlDatabase
import org.thoughtcrime.securesms.sdk.StorageService
import org.thoughtcrime.securesms.sdk.WallClock

class AppDependencyProvider(
    val mainScheduler: MainScheduler,
    val backgroundExecutor: BackgroundExecutor,
    val clock: WallClock,
    val database: SqlDatabase,
    val blobStore: BlobStore,
    val remoteConfig: RemoteConfigValues,
    val accountValues: AccountValues,
    val jobManager: JobManager,
    val storageService: StorageService,
    val messageSender: MessageSender,
    val platformUi: PlatformUi
)

object AppDependencies {
    private var provider: AppDependencyProvider? = null

    @JvmStatic
    fun init(provider: AppDependencyProvider) {
        this.provider = provider
        databaseObserver = DatabaseObserver(provider.backgroundExecutor)
    }

    private val p: AppDependencyProvider get() = provider ?: error("AppDependencies not initialized")

    val mainScheduler: MainScheduler get() = p.mainScheduler
    val backgroundExecutor: BackgroundExecutor get() = p.backgroundExecutor
    val clock: WallClock get() = p.clock
    val database: SqlDatabase get() = p.database
    val blobStore: BlobStore get() = p.blobStore
    val remoteConfig: RemoteConfigValues get() = p.remoteConfig
    val accountValues: AccountValues get() = p.accountValues
    val jobManager: JobManager get() = p.jobManager
    val storageService: StorageService get() = p.storageService
    val messageSender: MessageSender get() = p.messageSender
    val platformUi: PlatformUi get() = p.platformUi

    lateinit var databaseObserver: DatabaseObserver
        private set
}

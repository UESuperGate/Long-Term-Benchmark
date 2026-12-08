/* Port of util/RemoteConfig (v8.33.2), reduced to the values this slice reads. */
package org.thoughtcrime.securesms.util

import org.thoughtcrime.securesms.dependencies.AppDependencies

object RemoteConfig {
    /** Whether the user is an internal user (sees internal-only features). */
    @JvmStatic
    val internalUser: Boolean
        get() = AppDependencies.remoteConfig.internalUser
}

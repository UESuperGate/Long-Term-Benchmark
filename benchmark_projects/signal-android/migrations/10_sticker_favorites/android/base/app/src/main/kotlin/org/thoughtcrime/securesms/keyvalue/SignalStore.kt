/* Port of keyvalue/SignalStore (v8.33.2), reduced to the account values this slice reads. */
package org.thoughtcrime.securesms.keyvalue

import org.thoughtcrime.securesms.dependencies.AppDependencies

object SignalStore {
    object account {
        val isMultiDevice: Boolean
            get() = AppDependencies.accountValues.isMultiDevice
    }
}

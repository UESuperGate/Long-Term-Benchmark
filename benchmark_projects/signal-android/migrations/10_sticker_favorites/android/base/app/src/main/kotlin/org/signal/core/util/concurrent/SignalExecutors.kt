/*
 * Port of the coroutine dispatch the slice relies on: `withContext(SignalDispatchers.IO) { ... }` followed by main-thread
 * work becomes [SignalDispatchers.io], and `viewModelScope.launch { }` continuations run on the main scheduler.
 */
package org.signal.core.util.concurrent

import org.thoughtcrime.securesms.dependencies.AppDependencies

object SignalExecutors {
    object BOUNDED_IO {
        fun execute(block: () -> Unit) = AppDependencies.backgroundExecutor.execute(block)
    }
}

object SignalDispatchers {
    /** Runs [work] on a background thread, then delivers its result to [onMain] on the main thread. */
    fun <T> io(work: () -> T, onMain: (T) -> Unit) {
        AppDependencies.backgroundExecutor.execute {
            val result = work()
            AppDependencies.mainScheduler.post { onMain(result) }
        }
    }

    /** `viewModelScope.launch { }` from the main thread: the block runs after the current main-thread work. */
    fun main(block: () -> Unit) = AppDependencies.mainScheduler.post(block)
}

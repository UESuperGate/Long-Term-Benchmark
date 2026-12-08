/*
 * Platform helpers of libraries/featureflag and libraries/core (Element X Android v26.09.2), reduced to
 * what the global search screen needs. [Poller] stands in for `while (condition) delay(intervalMs)` loops
 * launched in a coroutine scope.
 */
package io.element.android.libraries.core

enum class FeatureFlags(val key: String, val defaultValue: Boolean) {
    MessageSearch("feature.message_search", false),
}

interface FeatureFlagService {
    fun isFeatureEnabled(flag: FeatureFlags): Boolean
}

/** A launched job which can be cancelled. */
fun interface Cancellable {
    fun cancel()
}

interface Poller {
    /**
     * Re-evaluates [condition] every [intervalMs] milliseconds and calls [onDone] once it returns false.
     * The returned job stops polling when cancelled.
     */
    fun pollWhile(intervalMs: Long, condition: () -> Boolean, onDone: () -> Unit): Cancellable
}

/** Mirrors libraries/architecture AsyncData. */
sealed interface AsyncData<out T> {
    data object Uninitialized : AsyncData<Nothing>
    data class Loading<T>(val prevData: T? = null) : AsyncData<T>
    data class Success<T>(val data: T) : AsyncData<T>
}

fun <T> AsyncData<T>.dataOrNull(): T? = when (this) {
    is AsyncData.Success -> data
    is AsyncData.Loading -> prevData
    AsyncData.Uninitialized -> null
}

/* Port of util/Resource.kt (r/50610) with a minimal StateFlow stand-in: observers see every value set on the main thread. */
package org.wikipedia.util

open class Resource<T> {
    class Loading<T> : Resource<T>()
    class Success<T>(val data: T) : Resource<T>()
    class Error<T>(val throwable: Throwable) : Resource<T>()
}

class MutableStateFlow<T>(initial: T) {
    private val collectors = mutableListOf<(T) -> Unit>()

    var value: T = initial
        set(v) {
            field = v
            collectors.toList().forEach { it(v) }
        }

    /** Like `collectLatest` started on the main thread: receives the current value, then every new one. */
    fun collect(collector: (T) -> Unit) {
        collectors += collector
        collector(value)
    }

    fun clearCollectors() = collectors.clear()
}

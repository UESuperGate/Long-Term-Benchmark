package org.signal.core.ui.compose

enum class DialogResult { POSITIVE, NEGATIVE, DISMISSED }

class DialogController<T> {
  var nextResult: DialogResult = DialogResult.NEGATIVE
  var showCount: Int = 0
  var onShow: (() -> Unit)? = null
  private var pending: kotlinx.coroutines.CompletableDeferred<DialogResult>? = null
  suspend fun show(value: T): DialogResult {
    showCount += 1
    val answer = kotlinx.coroutines.CompletableDeferred<DialogResult>(); pending = answer
    checkNotNull(onShow) { "Dialog has no mounted UI owner" }.invoke()
    return answer.await()
  }
  fun respond(value: DialogResult) { pending?.complete(value); pending = null }
}

class PermissionController(val permission: String, val permanentDenialMessage: Int) {
  suspend fun request(): Boolean = true
}

object SignalIcons { object SpeakerSlash; object QualityHigh; object QualityHighSlash; object ViewOnce }

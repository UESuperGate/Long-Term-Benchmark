/*
 * Stand-ins for MaterialAlertDialogBuilder and PopupMenu: production code builds them and shows them through the
 * DialogHost leaf; the owner answers them on behalf of the user.
 */
package org.wikipedia.views

import org.wikipedia.WikipediaApp
import org.wikipedia.sdk.ShownDialog

class AlertDialog(
    val title: String?,
    val message: String?,
    val positiveButton: String?,
    val negativeButton: String?,
    private val onPositive: ((AlertDialog) -> Unit)?,
    private val onNegative: ((AlertDialog) -> Unit)?
) : ShownDialog {
    fun clickPositive() { onPositive?.invoke(this) ?: dismiss() }

    fun clickNegative() { onNegative?.invoke(this) ?: dismiss() }

    fun dismiss() = WikipediaApp.instance.dialogs.dismiss(this)
}

class MaterialAlertDialogBuilder {
    private var title: String? = null
    private var message: String? = null
    private var positive: Pair<String, ((AlertDialog) -> Unit)?>? = null
    private var negative: Pair<String, ((AlertDialog) -> Unit)?>? = null

    fun setTitle(title: String) = apply { this.title = title }
    fun setMessage(message: String) = apply { this.message = message }
    fun setPositiveButton(text: String, listener: ((AlertDialog) -> Unit)?) = apply { positive = text to listener }
    fun setNegativeButton(text: String, listener: ((AlertDialog) -> Unit)?) = apply { negative = text to listener }

    fun show(): AlertDialog {
        val dialog = AlertDialog(title, message, positive?.first, negative?.first, positive?.second, negative?.second)
        WikipediaApp.instance.dialogs.show(dialog)
        return dialog
    }
}

/** android.widget.PopupMenu: clicking an item calls the click listener and then dismisses the menu. */
class PopupMenu(val items: List<String>) : ShownDialog {
    private var clickListener: ((String) -> Boolean)? = null
    private var dismissListener: (() -> Unit)? = null

    fun setOnMenuItemClickListener(listener: (String) -> Boolean) { clickListener = listener }
    fun setOnDismissListener(listener: () -> Unit) { dismissListener = listener }

    fun show() = WikipediaApp.instance.dialogs.show(this)

    fun clickItem(item: String) {
        clickListener?.invoke(item)
        dismiss()
    }

    fun dismiss() {
        WikipediaApp.instance.dialogs.dismiss(this)
        dismissListener?.invoke()
    }
}

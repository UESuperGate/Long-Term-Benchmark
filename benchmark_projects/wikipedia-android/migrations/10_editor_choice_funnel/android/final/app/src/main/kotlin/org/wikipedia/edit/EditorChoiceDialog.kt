/*
 * Port of edit/EditorChoiceDialog.kt (r/50610). The Compose content (EditorChoiceContent and its remembered state) is
 * kept as EditorChoiceContent; string resources are replaced by their resource names.
 */
package org.wikipedia.edit

import org.wikipedia.WikipediaApp
import org.wikipedia.analytics.testkitchen.TestKitchenAdapter
import org.wikipedia.sdk.ShownDialog
import org.wikipedia.settings.Prefs

const val EDITOR_CHOICE_VE = 0
const val EDITOR_CHOICE_SOURCE = 1

data class EditorChoiceDialogConfig(
    val dialogTitle: String,
    val confirmButtonText: String,
    val isInSettingsScreen: Boolean
)

private val instrument get() = TestKitchenAdapter.client.getInstrument("apps-editing")

fun showEditorChoiceDialog(
    isSettingsScreen: Boolean,
    onResult: (editorChoice: Int, dontShowAgain: Boolean) -> Unit
) {

    val dialogConfig = if (isSettingsScreen) {
        instrument.submitInteraction(
            action = "click",
            actionSource = "settings",
            elementId = "editing_method"
        )
        EditorChoiceDialogConfig(
            dialogTitle = "editor_select_title_settings_screen",
            confirmButtonText = "editor_select_save_btn_settings_screen",
            isInSettingsScreen = true
        )
    } else {
        instrument.submitInteraction(
            action = "impression",
            actionSource = "edit_choice_select"
        )
        EditorChoiceDialogConfig(
            dialogTitle = "editor_select_dialog_title",
            confirmButtonText = "editor_select_dialog_continue",
            isInSettingsScreen = false
        )
    }

    lateinit var dialog: EditorChoiceContent
    dialog = EditorChoiceContent(
        initialChoice = Prefs.editorModeChoice,
        dialogConfigData = dialogConfig,
        onCancel = {
            if (!isSettingsScreen) {
                instrument.submitInteraction(
                    action = "click",
                    actionSource = "edit_choice_select",
                    elementId = "edit_choice_cancel"
                )
            } else {
                instrument.submitInteraction(
                    action = "click",
                    actionSource = "settings",
                    elementId = "cancel_editing_button"
                )
            }
            WikipediaApp.instance.dialogs.dismiss(dialog)
        },
        onConfirm = { editorChoice, dontShowAgain ->
            if (!isSettingsScreen) {
                instrument.submitInteraction(
                    action = "click",
                    actionSource = "edit_choice_select",
                    elementId = "edit_choice_submit",
                    actionContext = mapOf(
                        "edit_choice" to if (editorChoice == EDITOR_CHOICE_VE) "visual" else "source",
                        "is_default" to dontShowAgain
                    )
                )
            } else {
                instrument.submitInteraction(
                    action = "click",
                    actionSource = "settings",
                    elementId = if (editorChoice == EDITOR_CHOICE_VE) "visual_editing" else "source_editing"
                )
            }
            onResult(editorChoice, dontShowAgain)
            WikipediaApp.instance.dialogs.dismiss(dialog)
        }
    )
    WikipediaApp.instance.dialogs.show(dialog)
}

/** The dialog content: two editor options (radio group), the "don't show again" checkbox outside settings, and buttons. */
class EditorChoiceContent(
    initialChoice: Int,
    val dialogConfigData: EditorChoiceDialogConfig,
    private val onCancel: () -> Unit = {},
    private val onConfirm: (editorChoice: Int, dontShowAgain: Boolean) -> Unit = { _, _ -> }
) : ShownDialog {
    var selectedEditor = initialChoice
        private set
    var dontShowAgain = false
        private set

    val showsDontShowAgain: Boolean get() = !dialogConfigData.isInSettingsScreen

    /** The visual editor option shows an "open in new" icon outside settings. */
    val shouldShowOpenInNewIcon: Boolean get() = !dialogConfigData.isInSettingsScreen

    fun selectEditor(choice: Int) {
        selectedEditor = choice
    }

    fun toggleDontShowAgain() {
        if (showsDontShowAgain) {
            dontShowAgain = !dontShowAgain
        }
    }

    fun clickCancel() = onCancel()

    fun clickConfirm() = onConfirm(selectedEditor, dontShowAgain)
}

/*
 * Port of edit/EditSectionActivity.kt (r/50610), reduced to the source editor's funnel: loading the section, the
 * preview and summary steps, saving, waiting for the new revision, failures and leaving the editor. Views are replaced
 * by the [step] they show; edit notices, captchas, temporary-account dialogs, image insertion and the syntax toolbar are
 * not part of the slice.
 */
package org.wikipedia.edit

import org.wikipedia.WikipediaApp
import org.wikipedia.dataclient.WikiSite
import org.wikipedia.analytics.eventplatform.EditAttemptStepEvent
import org.wikipedia.page.PageTitle
import org.wikipedia.sdk.HostedActivity
import org.wikipedia.util.FeedbackUtil
import org.wikipedia.util.Resource
import org.wikipedia.views.MaterialAlertDialogBuilder

class EditSectionActivity(private val extras: Map<String, Any?>, private val wikiSite: WikiSite) : HostedActivity {
    override val activityName = "EditSectionActivity"

    enum class Step { LOADING, EDITING, PREVIEW, SUMMARY, SAVING, ERROR }

    lateinit var viewModel: EditSectionViewModel
        private set

    var step = Step.LOADING
        private set
    var text: String = ""
        private set
    private var sectionTextModified = false
    private val editPreviewActive get() = step == Step.PREVIEW
    private val editSummaryActive get() = step == Step.SUMMARY

    fun onCreate(savedInstanceState: Map<String, Any?>?) {
        viewModel = EditSectionViewModel(
            PageTitle(extras[EXTRA_TITLE] as String, wikiSite),
            extras[EXTRA_INVOKE_SOURCE] as String,
            extras[EXTRA_SECTION_ID] as Int,
            extras[EXTRA_SECTION_ANCHOR] as String?,
            extras[EXTRA_HIGHLIGHT_TEXT] as String?
        )
        viewModel.fetchSectionTextState.collect {
            // Only send the editing start log event if the activity is created for the first time
            if (savedInstanceState == null && it !is Resource.Loading) {
                EditAttemptStepEvent.logInit(pageTitle = viewModel.pageTitle, editCount = viewModel.editCount)
            }
            when (it) {
                is Resource.Loading -> {
                    step = Step.LOADING
                }
                is Resource.Success -> {
                    displaySectionText()
                    it.data?.let { error ->
                        FeedbackUtil.showMessage(error)
                    }
                }
                is Resource.Error -> {
                    EditAttemptStepEvent.logAbort(pageTitle = viewModel.pageTitle, editCount = viewModel.editCount)
                    step = Step.ERROR
                }
            }
        }

        viewModel.postEditState.collect {
            when (it) {
                is Resource.Loading -> {
                    step = Step.SAVING
                }
                is Resource.Success -> {
                    it.data.run {
                        when {
                            editSucceeded -> viewModel.waitForRevisionUpdate(newRevId)
                            code != null -> onEditFailure(MwException(code, info))
                            else -> onEditFailure(IllegalStateException("Received unrecognized edit response"))
                        }
                    }
                }
                is Resource.Error -> {
                    onEditFailure(it.throwable)
                }
            }
        }

        viewModel.waitForRevisionState.collect {
            if (it is Resource.Success) {
                onEditSuccess(it.data)
            }
        }
    }

    private fun displaySectionText() {
        text = viewModel.sectionWikitext.orEmpty()
        sectionTextModified = false
        step = Step.EDITING
    }

    /** The user changed the wikitext in the edit field. */
    fun onTextChanged(newText: String) {
        text = newText
        sectionTextModified = text != viewModel.sectionWikitextOriginal
    }

    private fun onEditSuccess(revID: Long) {
        EditAttemptStepEvent.logSaveSuccess(
            pageTitle = viewModel.pageTitle,
            revisionId = revID,
            editCount = (viewModel.editCount + 1)
        )
        // TODO: remove the artificial delay and use the new revision ID returned to request the updated version of the page.
        WikipediaApp.instance.mainScheduler.postDelayed(2000) {
            // Build intent that includes the section we were editing, so we can scroll to it later
            WikipediaApp.instance.activities.finish(this, EditHandler.RESULT_REFRESH_PAGE,
                mapOf(EXTRA_SECTION_ID to viewModel.sectionID, EXTRA_REV_ID to revID))
        }
    }

    private fun onEditFailure(caught: Throwable) {
        EditAttemptStepEvent.logSaveFailure(
            pageTitle = viewModel.pageTitle,
            editCount = viewModel.editCount
        )
        step = Step.SUMMARY
        if (caught is MwException) {
            MaterialAlertDialogBuilder()
                .setTitle(caught.code)
                .setMessage(caught.info.orEmpty())
                .setPositiveButton("ok", null)
                .show()
        } else {
            MaterialAlertDialogBuilder()
                .setTitle("dialog_message_edit_failed")
                .setMessage(caught.message.orEmpty())
                .setPositiveButton("dialog_message_edit_failed_retry") { dialog ->
                    dialog.dismiss()
                    doSave()
                }
                .setNegativeButton("dialog_message_edit_failed_cancel") { dialog -> dialog.dismiss() }
                .show()
        }
    }

    private fun doSave() {
        viewModel.postEdit(summaryText = "/* ${viewModel.sectionAnchor.orEmpty()} */ ", editSectionText = text)
    }

    /** The "next" action of the toolbar: preview, then the edit summary, then save. */
    fun clickNextButton() {
        when {
            editSummaryActive -> {
                doSave()
                EditAttemptStepEvent.logSaveAttempt(
                    pageTitle = viewModel.pageTitle,
                    editCount = viewModel.editCount
                )
            }
            editPreviewActive -> {
                step = Step.SUMMARY
            }
            step == Step.EDITING -> {
                // we must be showing the editing window, so show the Preview.
                step = Step.PREVIEW
                EditAttemptStepEvent.logSaveIntent(
                    pageTitle = viewModel.pageTitle,
                    editCount = viewModel.editCount
                )
            }
        }
    }

    override fun onBackPressed() {
        if (step == Step.SAVING) {
            return
        }
        if (editSummaryActive) {
            step = Step.PREVIEW
            return
        }
        if (editPreviewActive) {
            step = Step.EDITING
            return
        }
        if (sectionTextModified) {
            doExitActionWithConfirmationDialog { finish() }
            return
        }
        finish()
    }

    private fun finish() {
        WikipediaApp.instance.activities.finish(this, RESULT_CANCELED, emptyMap())
    }

    private fun doExitActionWithConfirmationDialog(action: () -> Unit) {
        if (sectionTextModified) {
            MaterialAlertDialogBuilder()
                .setMessage("edit_abandon_confirm")
                .setPositiveButton("edit_abandon_confirm_yes") { dialog ->
                    EditAttemptStepEvent.logAbort(
                        pageTitle = viewModel.pageTitle,
                        editCount = viewModel.editCount
                    )
                    dialog.dismiss()
                    action()
                }
                .setNegativeButton("edit_abandon_confirm_no") { dialog -> dialog.dismiss() }
                .show()
        } else {
            action()
        }
    }

    companion object {
        const val EXTRA_SECTION_ID = "org.wikipedia.edit_section.sectionid"
        const val EXTRA_SECTION_ANCHOR = "org.wikipedia.edit_section.anchor"
        const val EXTRA_HIGHLIGHT_TEXT = "org.wikipedia.edit_section.highlight"
        const val EXTRA_REV_ID = "org.wikipedia.edit_section.revid"
        const val EXTRA_TITLE = "org.wikipedia.edit_section.title"
        const val EXTRA_INVOKE_SOURCE = "org.wikipedia.edit_section.invokesource"
        const val RESULT_CANCELED = 0

        fun newIntent(sectionId: Int, sectionAnchor: String?, title: PageTitle, invokeSource: String, highlightText: String? = null): Map<String, Any?> {
            return mapOf(
                EXTRA_SECTION_ID to sectionId,
                EXTRA_SECTION_ANCHOR to sectionAnchor,
                EXTRA_TITLE to title.prefixedText,
                EXTRA_INVOKE_SOURCE to invokeSource,
                EXTRA_HIGHLIGHT_TEXT to highlightText
            )
        }
    }
}

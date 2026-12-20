package org.wordpress.android.support.unified.ui

import androidx.compose.runtime.Composable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import org.wordpress.android.support.unified.model.AttachmentState
import org.wordpress.android.support.unified.model.VideoDownloadState
import org.wordpress.android.support.unified.util.AttachmentActionsListener

object UnifiedSupportActivity {
    const val AUTHORIZATION_TAG = "Authorization"
}

@Composable
fun AttachmentFullscreenImagePreview(
    imageUrl: String,
    authorizationHeader: String,
    onDismiss: () -> Unit,
    onDownload: () -> Unit,
) = Unit

@Composable
fun AttachmentFullscreenVideoPlayer(
    videoUrl: String,
    onDismiss: () -> Unit,
    onDownload: () -> Unit,
    downloadState: VideoDownloadState,
    onStartVideoDownload: (String) -> Unit,
    onResetVideoDownloadState: () -> Unit,
) = Unit

@Composable
fun TicketMainContentView(
    messageText: String,
    includeAppLogs: Boolean,
    onMessageChanged: (String) -> Unit,
    onIncludeAppLogsChanged: (Boolean) -> Unit,
    enabled: Boolean = true,
    attachmentState: AttachmentState = AttachmentState(),
    attachmentActionsListener: AttachmentActionsListener,
) {
    Column(Modifier.fillMaxWidth()) {
        // The draft remains editable while a request is pending; send/mutation controls
        // are gated by the upstream detail screen and ViewModel concurrency guard.
        OutlinedTextField(value = messageText, onValueChange = onMessageChanged,
            modifier = Modifier.fillMaxWidth().semantics { contentDescription = "Message" })
        Button(onClick = attachmentActionsListener::onAddImageClick, enabled = enabled) { Text("Add screenshots") }
        for (uri in attachmentState.acceptedUris) { Text(uri.lastPathSegment ?: uri.toString()) }
        Row {
            Checkbox(checked = includeAppLogs, onCheckedChange = onIncludeAppLogsChanged, enabled = enabled,
                modifier = Modifier.semantics { contentDescription = "Include app logs" })
            Text("Include app logs")
        }
    }
}

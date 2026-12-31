import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { WpNetworkMonitor } from '../../connectivity/WpNetworkMonitor';
import {
  FeedbackFormAttachment,
  FeedbackFormAttachmentKind,
  FEEDBACK_FORM_MAX_ATTACHMENT_BYTES,
  FEEDBACK_FORM_MAX_ATTACHMENTS,
  feedbackFormSupportsMime
} from '../model/FeedbackForm/FeedbackFormTypes';
import { FeedbackFormTempFiles } from '../util/FeedbackFormTempFiles';
import { ZendeskSupportFacade, ZendeskUploadFile } from '../service/ZendeskSupportFacade';
import { AppLog } from '../logging/AppLog';
import { AppLogTag } from '../logging/AppLogTag';

@ObservedV2
export class FeedbackFormPageViewModel {
  @Trace message: string = '';
  @Trace attachments: FeedbackFormAttachment[] = [];
  @Trace submitting: boolean = false;
  @Trace progressMessage: Resource | undefined = undefined;
  @Trace errorDialogMessage: string = '';
  @Trace showErrorDialog: boolean = false;
  feedbackPrefix: string = '';

  updateMessage(value: string): void {
    this.message = value.slice(0, 500);
  }

  removeAttachment(uri: string): void {
    this.attachments = this.attachments.filter((item: FeedbackFormAttachment) => item.uri !== uri);
  }

  clearErrorDialog(): void {
    this.showErrorDialog = false;
    this.errorDialogMessage = '';
  }

  private statUriSize(uri: string): number {
    try {
      const st = fs.statSync(uri);
      return st.size;
    } catch (_e) {
      return 0;
    }
  }

  private guessMime(uri: string): string {
    const lower = uri.toLowerCase();
    if (lower.endsWith('.mp4') || lower.endsWith('.mov') || lower.endsWith('.webm')) {
      return 'video/mp4';
    }
    if (lower.endsWith('.png')) {
      return 'image/png';
    }
    if (lower.endsWith('.gif')) {
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  addAttachmentFromUri(uri: string): void {
    if (uri.length === 0) {
      return;
    }
    if (this.attachments.length >= FEEDBACK_FORM_MAX_ATTACHMENTS) {
      promptAction.showToast({ message: $r('app.string.feedback_form_max_attachments_reached') });
      return;
    }
    if (this.attachments.some((a: FeedbackFormAttachment) => a.uri === uri)) {
      promptAction.showToast({ message: $r('app.string.feedback_form_attachment_already_added') });
      return;
    }
    const size = this.statUriSize(uri);
    if (size > FEEDBACK_FORM_MAX_ATTACHMENT_BYTES) {
      promptAction.showToast({ message: $r('app.string.feedback_form_attachment_too_large') });
      return;
    }
    const mimeType = this.guessMime(uri);
    if (!feedbackFormSupportsMime(mimeType)) {
      promptAction.showToast({ message: $r('app.string.feedback_form_unsupported_attachment') });
      return;
    }
    const kind = mimeType.startsWith('video') ? FeedbackFormAttachmentKind.VIDEO : FeedbackFormAttachmentKind.IMAGE;
    this.attachments = [...this.attachments, { uri: uri, size: size, mimeType: mimeType, kind: kind }];
  }

  async submit(context: common.UIAbilityContext, onSuccess: () => void): Promise<void> {
    if (this.submitting || this.message.length === 0) {
      return;
    }
    if (!(await WpNetworkMonitor.isNetworkAvailable())) {
      return;
    }
    this.submitting = true;
    const prefix = this.feedbackPrefix.length > 0 ? `[${this.feedbackPrefix}] ` : '';
    const description = prefix + this.message;
    try {
      let tokens: string[] = [];
      if (this.attachments.length > 0) {
        this.progressMessage = $r('app.string.uploading');
        const tempPaths = await FeedbackFormTempFiles.materialize(context, this.attachments);
        try {
          const uploadFiles: ZendeskUploadFile[] = [];
          for (let i = 0; i < tempPaths.length; i++) {
            const path = tempPaths[i];
            const slash = path.lastIndexOf('/');
            const fileName = slash >= 0 ? path.substring(slash + 1) : path;
            const mime = this.attachments[i]?.mimeType ?? this.guessMime(path);
            uploadFiles.push({ path: path, fileName: fileName, mimeType: mime });
          }
          tokens = await ZendeskSupportFacade.uploadFeedbackAttachments(uploadFiles);
        } catch (e) {
          this.progressMessage = undefined;
          const msg = e instanceof Error ? e.message : '';
          this.onFailure(msg);
          return;
        } finally {
          FeedbackFormTempFiles.deleteAll(tempPaths);
        }
      }
      this.progressMessage = $r('app.string.sending');
      await ZendeskSupportFacade.ensureAnonymousIdentity();
      const err = await ZendeskSupportFacade.submitFeedback(description, tokens);
      this.progressMessage = undefined;
      if (err !== undefined) {
        this.onFailure(err);
        return;
      }
      promptAction.showToast({ message: $r('app.string.feedback_form_success') });
      onSuccess();
    } catch (e) {
      this.progressMessage = undefined;
      AppLog.e(AppLogTag.SUPPORT, `submit feedback failed: ${e}`);
      this.onFailure(e instanceof Error ? e.message : '');
    } finally {
      this.submitting = false;
    }
  }

  private onFailure(errorMessage: string): void {
    if (errorMessage.length === 0) {
      promptAction.showToast({ message: $r('app.string.feedback_form_failure') });
    } else {
      this.errorDialogMessage = errorMessage;
      this.showErrorDialog = true;
    }
  }
}
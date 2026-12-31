import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { common } from '@kit.AbilityKit';
import { FeedbackFormAttachment } from './model/FeedbackForm/FeedbackFormTypes';
import { FeedbackFormPageViewModel } from './viewmodel/FeedbackFormPageViewModel';

interface FeedbackFormRouteParams {
  extra_feedback_prefix?: string;
}

@Builder
export function FeedbackFormPageBuilder() { FeedbackFormPage() }

@ComponentV2
export struct FeedbackFormPage {
  private pathStack: NavPathStack = new NavPathStack();
  private uiContext?: common.UIAbilityContext;
  @Local private vm: FeedbackFormPageViewModel = new FeedbackFormPageViewModel();
  @Local private showDiscard: boolean = false;
  @Local private inputFocused: boolean = false;

  private closePage(): void {
    if (this.vm.message.length === 0 && this.vm.attachments.length === 0) {
      this.pathStack.pop();
    } else {
      this.showDiscard = true;
    }
  }

  private async chooseMedia(): Promise<void> {
    if (this.vm.attachments.length >= 5) {
      return;
    }
    const picker = new photoAccessHelper.PhotoViewPicker();
    try {
      const result = await picker.select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE,
        maxSelectNumber: 5 - this.vm.attachments.length
      });
      const uris = result.photoUris ?? [];
      for (let i = 0; i < uris.length; i++) {
        this.vm.addAttachmentFromUri(uris[i]);
      }
    } catch (_e) {
      // user cancelled picker
    }
  }

  @Builder
  private discardDialog() {
    Column({ space: 16 }) {
      Text($r('app.string.feedback_form_discard')).fontSize(20)
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.showDiscard = false; })
        Button($r('app.string.discard')).onClick(() => { this.showDiscard = false; this.pathStack.pop(); })
      }.width('100%').justifyContent(FlexAlign.End)
    }.width('100%').padding(24)
  }

  @Builder
  private progressOverlay() {
    Column({ space: 12 }) {
      LoadingProgress().width(36).height(36)
      if (this.vm.progressMessage !== undefined) {
        Text(this.vm.progressMessage).fontSize(16)
      }
    }.padding(24).backgroundColor($r('app.color.white')).borderRadius(12)
  }

  @Builder
  private errorDialog() {
    Column({ space: 16 }) {
      Text($r('app.string.feedback_form_failure')).fontSize(20)
      Text(this.vm.errorDialogMessage).fontSize(14)
      Button($r('app.string.ok')).onClick(() => { this.vm.clearErrorDialog(); })
    }.width('90%').padding(24).backgroundColor($r('app.color.white'))
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          Row() {
            Text('×').fontSize(26).onClick(() => { this.closePage(); })
            Text($r('app.string.feedback_form_title')).fontSize(20).margin({ left: 24 })
          }.height(56).width('100%').padding({ left: 16, right: 16 })
          Scroll() {
            Column() {
              Column() {
                Text() {
                  Span($r('app.string.feedback_form_note_text'))
                  Span($r('app.string.feedback_form_note_link_wordpress')).onClick(() => {
                    this.pathStack.replacePathByName('SupportPage', null);
                    this.pathStack.pop();
                  })
                }.width('100%').padding({ bottom: 12 })
                TextArea({ placeholder: $r('app.string.feedback_form_message_hint'), text: this.vm.message })
                  .height(180).width('100%').margin({ top: 12 }).maxLength(500)
                  .defaultFocus(this.inputFocused)
                  .onChange((value: string) => { this.vm.updateMessage(value); })
              }.width('100%').padding({ left: 18, right: 18, top: 12, bottom: 12 })
              if (this.vm.attachments.length > 0) {
                Scroll() {
                  Row({ space: 8 }) {
                    ForEach(this.vm.attachments, (item: FeedbackFormAttachment) => {
                      Column() {
                        if (item.kind === 'video') {
                          Text('▶').width(96).height(96).textAlign(TextAlign.Center)
                            .backgroundColor($r('app.color.design_default_color_surface'))
                        } else {
                          Image(item.uri).width(96).height(96).objectFit(ImageFit.Cover)
                        }
                        Button($r('app.string.remove')).onClick(() => { this.vm.removeAttachment(item.uri); })
                      }
                    }, (item: FeedbackFormAttachment) => `${item.uri}:${item.size}:${item.mimeType}`)
                  }
                }.scrollable(ScrollDirection.Horizontal).align(Alignment.Start).width('100%')
                  .padding({ left: 18, right: 18, top: 12, bottom: 12 })
              }
              Row() {
                Image($r('app.media.ic_attachment_link')).width(24).height(24)
                Text($r('app.string.feedback_form_add_attachments')).margin({ left: 10 })
              }.width('100%').padding({ left: 18, right: 18, top: 12, bottom: 12 })
                .onClick(() => { void this.chooseMedia(); })
              Button($r('app.string.submit')).width('100%').enabled(this.vm.message.length > 0 && !this.vm.submitting)
                .onClick(() => {
                  if (this.uiContext !== undefined) {
                    void this.vm.submit(this.uiContext, () => { this.pathStack.pop(); });
                  }
                }).margin({ top: 12, bottom: 12, left: 18, right: 18 })
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%')
        if (this.vm.progressMessage !== undefined) {
          Column() { this.progressOverlay() }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor('rgba(0,0,0,0.35)')
        }
        if (this.showDiscard) {
          Column() { this.discardDialog() }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor('rgba(0,0,0,0.35)').onClick(() => {})
        }
        if (this.vm.showErrorDialog) {
          Column() { this.errorDialog() }.width('100%').height('100%').justifyContent(FlexAlign.Center)
            .backgroundColor('rgba(0,0,0,0.35)')
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.uiContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      this.inputFocused = true;
      const params = ctx.pathInfo.param as FeedbackFormRouteParams;
      if (params?.extra_feedback_prefix !== undefined) {
        this.vm.feedbackPrefix = params.extra_feedback_prefix;
      }
    })
  }
}
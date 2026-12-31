import { UnifiedCommentsEditPage2ViewModel } from './viewmodel/UnifiedCommentsEditPage2ViewModel';
import { selectedSiteStore } from '../sites/SelectedSiteStore';

@Builder
export function UnifiedCommentsEditPage2Builder() {
  UnifiedCommentsEditPage2()
}

@ComponentV2
export struct UnifiedCommentsEditPage2 {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: UnifiedCommentsEditPage2ViewModel = new UnifiedCommentsEditPage2ViewModel();

  private back(): void {
    if (this.vm.saving) { return; }
    if (this.vm.changed()) { this.vm.showDiscard = true; } else { this.pathStack.pop(); }
  }

  @Builder
  field(label: Resource, field: string, errorText: Resource) {
    Column({ space: 4 }) {
      Text(label)
      if (field === 'comment') {
        TextArea({ text: this.vm.comment })
          .height(140)
          .onChange((v: string) => this.vm.setField(field, v))
      } else {
        TextInput({ text: field === 'name' ? this.vm.name : field === 'url' ? this.vm.url : this.vm.email })
          .type(field === 'email' ? InputType.Email : InputType.Normal)
          .onChange((v: string) => this.vm.setField(field, v))
      }
      if ((field === 'name' && this.vm.nameError) || (field === 'url' && this.vm.urlError) || (field === 'email' && this.vm.emailError) || (field === 'comment' && this.vm.commentError)) { Text(errorText).fontColor($r('app.color.error')) }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('×').onClick(() => this.back())
          Text($r('app.string.edit_comment')).layoutWeight(1)
          Button($r('app.string.comment_edit_menu_done'))
            .enabled(this.vm.canSave())
            .onClick(() => {
              void (async () => {
                const ok = await this.vm.save();
                if (ok) {
                  this.pathStack.pop({ success: true });
                }
              })();
            })
        }.width('100%')
        if (this.vm.loading || this.vm.saving) {
          Column({ space: 16 }) {
            LoadingProgress().width(40).height(40)
            Text(this.vm.saving ? $r('app.string.saving_changes') : $r('app.string.loading'))
          }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        } else if (this.vm.loadFailed) {
          Column() {
            Text($r('app.string.error_load_comment')).padding(16)
          }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column({ space: 16 }) {
              this.field($r('app.string.comment_edit_user_name'), 'name',
                $r('app.string.comment_edit_user_name_error'))
              this.field($r('app.string.comment_edit_web_address'), 'url',
                $r('app.string.comment_edit_web_address_error'))
              this.field($r('app.string.comment_edit_email_address'), 'email',
                $r('app.string.comment_edit_user_email_error'))
              this.field($r('app.string.comment_edit_comment'), 'comment',
                $r('app.string.comment_edit_comment_error'))
            }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
          }.layoutWeight(1).align(Alignment.TopStart)
        }
      }.height('100%').width('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      void (async () => {
        const params = ctx.pathInfo.param as Record<string, number>;
        const site = await selectedSiteStore.getSelectedSite();
        const commentId = params?.commentId ?? 0;
        if (site === null || commentId <= 0) {
          this.vm.loadError();
          return;
        }
        this.vm.bind(site, commentId);
        await this.vm.load();
      })();
    })
    .onBackPressed(() => { this.back(); return true; })
    .bindContentCover(this.vm.showDiscard, this.discardDialog(), { onDisappear: () => { this.vm.showDiscard = false; } })
  }

  @Builder
  discardDialog() {
    Column({ space: 16 }) {
      Text($r('app.string.comment_edit_cancel_dialog_title'))
      Text($r('app.string.comment_edit_cancel_dialog_message'))
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.vm.showDiscard = false; })
        Button($r('app.string.button_discard')).onClick(() => {
          this.vm.showDiscard = false;
          this.pathStack.pop();
        })
      }
    }.padding(24)
  }
}

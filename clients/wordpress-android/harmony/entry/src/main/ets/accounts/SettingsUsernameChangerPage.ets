import { SettingsUsernameChangerPageViewModel } from './viewmodel/SettingsUsernameChangerPageViewModel';
import { UsernameChangerRecyclerViewAdapter } from '../siteSettings/components/SiteSettingsTagListPage/UsernameChangerRecyclerViewAdapter';

interface UsernameChangerParams { username?: string; displayName?: string; }

@Builder
export function SettingsUsernameChangerPageBuilder() { SettingsUsernameChangerPage() }

@ComponentV2
export struct SettingsUsernameChangerPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: SettingsUsernameChangerPageViewModel = new SettingsUsernameChangerPageViewModel();
  @Local private showSheet: boolean = false;
  @Local private sheetKind: number = 0;

  private dismiss(): void {
    if (this.vm.changed()) { this.sheetKind = 1; this.showSheet = true; } else { this.pathStack.pop(); }
  }

  @Builder
  private confirmContent() {
    Column({ space: 16 }) {
      Text($r('app.string.settings_username_changer_confirm_dialog_title')).fontSize(20).fontWeight(FontWeight.Medium)
      Text($r('app.string.settings_username_changer_confirm_dialog_content', '', this.vm.selected, ''))
      TextInput({ text: this.vm.confirmation }).onChange((value: string) => { this.vm.confirmation = value; })
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.showSheet = false; })
        Button($r('app.string.settings_username_changer_confirm_dialog_positive_action'))
          .enabled(this.vm.confirmation === this.vm.selected && this.vm.selected.length > 0)
          .onClick(async () => {
            const ok = await this.vm.save();
            if (ok) {
              this.showSheet = false;
              this.pathStack.pop();
            } else {
              this.sheetKind = 2;
            }
          })
      }.width('100%').justifyContent(FlexAlign.End)
    }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
  }

  @Builder
  private discardContent() {
    Column({ space: 16 }) {
      Text($r('app.string.username_changer_dismiss_message'))
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.showSheet = false; })
        Button($r('app.string.username_changer_dismiss_button_positive')).onClick(() => {
          this.showSheet = false; this.pathStack.pop();
        })
      }.width('100%').justifyContent(FlexAlign.End)
    }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
  }

  @Builder
  private errorContent() {
    Column({ space: 16 }) {
      Text($r('app.string.signup_epilogue_error_generic'))
      Button($r('app.string.login_error_button')).onClick(() => { this.showSheet = false; })
    }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
  }

  @Builder
  private dialogContent() {
    if (this.sheetKind === 0) { this.confirmContent(); }
    else if (this.sheetKind === 1) { this.discardContent(); }
    else { this.errorContent(); }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('×').fontSize(28).onClick(() => { this.dismiss(); })
          Text($r('app.string.username_changer_title')).fontSize(20).layoutWeight(1).margin({ left: 24 })
          Button($r('app.string.username_changer_action')).enabled(this.vm.canSave())
            .onClick(() => { this.vm.confirmation = ''; this.sheetKind = 0; this.showSheet = true; })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Text($r('app.string.settings_username_changer_header', '', this.vm.original, ''))
          .width('100%').padding(16)
        Row() {
          if (this.vm.loading) { LoadingProgress().width(24).height(24).margin({ right: 16 }) }
          else { Image($r('app.media.ic_search_white_24dp')).width(24).height(24).margin({ right: 16 }) }
          TextInput({ text: this.vm.query, placeholder: $r('app.string.username_changer_hint') })
            .layoutWeight(1).onChange((value: string) => { this.vm.updateQuery(value); })
        }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 })
        Divider()
        if (!this.vm.loading) {
          UsernameChangerRecyclerViewAdapter({ items: this.vm.suggestions, selected: this.vm.selected,
            onSelect: (name: string) => { this.vm.select(name); } })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .bindSheet(this.showSheet, this.dialogContent(), { showClose: false,
        onDisappear: () => { this.showSheet = false; } })
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as UsernameChangerParams;
      this.vm.initialize(params?.username ?? '', params?.displayName ?? params?.username ?? '');
    }).onBackPressed(() => { this.dismiss(); return true; })
      .onDisAppear(() => { this.vm.dispose(); })
  }
}

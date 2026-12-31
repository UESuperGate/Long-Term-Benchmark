import { AccountSettingsPageViewModel, AccountClosureDialogState } from './viewmodel/AccountSettingsPageViewModel';
import { NavigationResultBus } from './service/NavigationResultBus';
import { UsernameChangerRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function AccountSettingsPageBuilder() { AccountSettingsPage() }

@ComponentV2
export struct AccountSettingsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: AccountSettingsPageViewModel = new AccountSettingsPageViewModel();
  @Local private editOpen: boolean = false;
  @Local private closureOpen: boolean = false;
  @Local private editKind: number = 0;
  @Local private value: string = '';
  @Local private confirmUsername: string = '';

  aboutToAppear(): void {
    void this.vm.onPageAppear();
  }

  @Builder
  private preference(label: Resource, summary: () => string, enabled: () => boolean, action: () => void) {
    Column() {
      Text(label).fontSize(16)
      if (summary().length > 0) { Text(summary()).fontSize(14) }
    }.alignItems(HorizontalAlign.Start).width('100%').padding(16).enabled(enabled()).onClick(action)
  }

  private okEnabled(): boolean {
    if (this.editKind === 0) { return this.vm.canSubmitEmail(this.value); }
    if (this.editKind === 1) { return this.vm.canSubmitWebAddress(this.value); }
  return this.vm.canSubmitPassword(this.value);
  }

  @Builder
  private editSheet() {
    Column({ space: 12 }) {
      if (this.editKind === 0) { Text($r('app.string.email_address')).fontSize(20) }
      else if (this.editKind === 1) { Text($r('app.string.web_address')).fontSize(20) }
      else { Text($r('app.string.change_password')).fontSize(20) }
      TextInput({ text: this.value }).type(this.editKind === 2 ? InputType.Password : InputType.Normal)
        .onChange((value: string) => { this.value = value; })
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.editOpen = false; })
        Button($r('app.string.ok')).enabled(this.okEnabled())
          .onClick(async () => {
            let ok = false;
            if (this.editKind === 0) { ok = await this.vm.submitEmail(this.value); }
            else if (this.editKind === 1) { ok = await this.vm.submitWebAddress(this.value); }
            else { ok = await this.vm.submitPassword(this.value); }
            if (ok) { this.editOpen = false; }
          })
      }.width('100%').justifyContent(FlexAlign.End)
    }.width('100%').padding(24)
  }

  @Builder
  private closureSheet() {
    Column({ space: 10 }) {
      if (this.vm.closureState === AccountClosureDialogState.ATOMIC_ERROR) {
        Text($r('app.string.account_closure_dialog_error_atomic_site'))
        Button($r('app.string.ok')).onClick(() => { this.vm.hideClosure(); this.closureOpen = false; })
      } else if (this.vm.closureState === AccountClosureDialogState.SUCCESS) {
        Text($r('app.string.account_closure_dialog_success_message'))
        Button($r('app.string.ok')).onClick(() => {
          this.vm.hideClosure();
          this.closureOpen = false;
          this.pathStack.clear();
        })
      } else if (this.vm.closureState === AccountClosureDialogState.ERROR) {
        Text(this.vm.closureError)
        Button($r('app.string.close')).onClick(() => { this.vm.hideClosure(); this.closureOpen = false; })
      } else {
        Text($r('app.string.account_closure_dialog_title')).fontWeight(FontWeight.Bold).width('100%')
          .textAlign(TextAlign.Center)
        Text($r('app.string.account_closure_dialog_message'))
        TextInput({ text: this.confirmUsername }).onChange((value: string) => { this.confirmUsername = value; })
        Row() {
          Button($r('app.string.cancel')).layoutWeight(1).enabled(this.vm.closureState !== AccountClosureDialogState.CLOSING)
            .onClick(() => { this.vm.hideClosure(); this.closureOpen = false; })
          Button($r('app.string.confirm')).layoutWeight(1)
            .enabled(this.confirmUsername.length > 0 && this.confirmUsername === this.vm.username &&
              this.vm.closureState !== AccountClosureDialogState.CLOSING)
            .onClick(() => { void this.vm.confirmAccountClosure(); })
        }.width('100%')
      }
    }.width('100%').padding(10)
  }

  @Builder
  private sitePickerSheet() {
    Column() {
      ForEach(this.vm.siteNames, (name: string, index: number) => {
        Row() {
          Column() {
            Text(name).fontSize(16)
            if (this.vm.siteDetails[index] !== undefined) {
              Text(this.vm.siteDetails[index]).fontSize(12)
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        }.width('100%').padding(16).onClick(() => { void this.vm.selectPrimarySite(index); })
      }, (name: string, index: number) => `${index}_${name}`)
    }.width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => { this.pathStack.pop(); })
          Text($r('app.string.account_settings')).fontSize(20).margin({ left: 24 }).layoutWeight(1)
        }.height(56).width('100%').padding({ left: 16, right: 16 })
        if (this.vm.pendingEmailBanner.length > 0) {
          Row() {
            Text(this.vm.pendingEmailBanner).layoutWeight(1)
            Text($r('app.string.discard')).onClick(() => { void this.vm.discardPendingEmail(); })
          }.width('100%').padding(12).backgroundColor('#FFF8E1')
        }
        if (this.vm.snackbar.length > 0) {
          Text(this.vm.snackbar).width('100%').padding(8).fontColor(Color.Red)
            .onClick(() => this.vm.clearSnackbar())
        }
        Scroll() {
          Column() {
            this.preference($r('app.string.username'), () => this.vm.username, () => this.vm.usernameEnabled, () => {
              const usernameParams: UsernameChangerRouteParams = { username: this.vm.username };
              this.pathStack.pushPathByName('SettingsUsernameChangerPage', usernameParams);
            })
            this.preference($r('app.string.email_address'), () => this.vm.email, () => this.vm.emailEnabled, () => {
              this.editKind = 0; this.value = this.vm.email; this.editOpen = true;
            })
            this.preference($r('app.string.primary_site'), () => this.vm.primarySite, () => true, () => {
              this.vm.onPrimarySiteRowTap();
            })
            if (this.vm.primarySiteDetail.length > 0) {
              Text(this.vm.primarySiteDetail).fontSize(12).padding({ left: 16, right: 16, bottom: 8 })
            }
            this.preference($r('app.string.web_address'), () => this.vm.webAddress, () => true, () => {
              this.editKind = 1; this.value = this.vm.webAddress; this.editOpen = true;
            })
            this.preference($r('app.string.change_password'), () => '', () => true, () => {
              this.editKind = 2; this.value = ''; this.editOpen = true;
            })
            Button($r('app.string.close_account')).width('100%').onClick(() => {
              this.confirmUsername = '';
              void this.vm.beginAccountClosure();
              this.closureOpen = true;
            })
            .bindSheet($$this.closureOpen, this.closureSheet(), { showClose: false })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).align(Alignment.TopStart)
        .bindSheet($$this.editOpen, this.editSheet(), { showClose: false })
        .bindSheet($$this.vm.sitePickerOpen, this.sitePickerSheet(), { showClose: true })
        if (this.vm.passwordProgress) {
          Row() {
            LoadingProgress().width(32).height(32)
          }.width('100%').justifyContent(FlexAlign.Center).padding(16)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
      .onShown(() => {
        const result = NavigationResultBus.consumeUsernameResult();
        if (result.length > 0) {
          this.vm.onUsernameResult(result);
        }
      })
  }
}
import { HelpPageViewModel } from './viewmodel/HelpPageViewModel';
import { common } from '@kit.AbilityKit';

@Builder
export function HelpPageBuilder() {
  HelpPage()
}

@ComponentV2
export struct HelpPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: HelpPageViewModel = new HelpPageViewModel();
  @Local private enableDialog: boolean = false;
  @Local private disableDialog: boolean = false;
  @Local private selectedPeriod: number = 0;
  @Local private supportOverlay: boolean = false;

  @Builder
  private simpleRow(title: Resource, action: () => void) {
    Text(title).width('100%').padding(24).fontSize(16).onClick(action)
  }

  @Builder
  private retentionRow(title: Resource, index: number) {
    Row() {
      Radio({ value: `${index}`, group: 'retention' }).checked(this.selectedPeriod === index)
        .onChange((checked: boolean) => { if (checked) { this.selectedPeriod = index; } })
      Text(title).layoutWeight(1)
    }.width('100%').onClick(() => { this.selectedPeriod = index; })
  }

  @Builder
  private enableTracking() {
    Column({ space: 12 }) {
      Text($r('app.string.track_network_requests')).fontSize(20)
      Text($r('app.string.network_requests_enable_dialog_description'))
      this.retentionRow($r('app.string.network_requests_retention_one_hour'), 0)
      this.retentionRow($r('app.string.network_requests_retention_one_day'), 1)
      this.retentionRow($r('app.string.network_requests_retention_one_week'), 2)
      this.retentionRow($r('app.string.network_requests_retention_until_cleared'), 3)
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.enableDialog = false; })
        Button($r('app.string.network_requests_enable')).onClick(() => {
          this.vm.setTracking(true, this.selectedPeriod); this.enableDialog = false;
        })
      }.justifyContent(FlexAlign.End).width('100%')
    }.padding(24).width('100%')
  }

  @Builder
  private disableTracking() {
    Column({ space: 12 }) {
      Text($r('app.string.network_requests_disable_tracking_title')).fontSize(20)
      Text($r('app.string.network_requests_disable_tracking_description'))
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.disableDialog = false; })
        Button($r('app.string.network_requests_disable')).onClick(() => {
          this.vm.setTracking(false, this.vm.retention); this.disableDialog = false;
        })
      }.justifyContent(FlexAlign.End).width('100%')
    }.padding(24).width('100%')
  }

  aboutToAppear(): void {
    void this.vm.load(getContext(this) as common.UIAbilityContext);
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(28).onClick(() => { this.pathStack.pop(); })
          Text($r('app.string.help')).fontSize(20).layoutWeight(1).margin({ left: 24 })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Scroll() {
          Column() {
            Column() {
              Text($r('app.string.support_forum_title')).fontSize(16)
              Text($r('app.string.support_forum_caption')).fontSize(12)
            }.alignItems(HorizontalAlign.Start).width('100%').padding(24).onClick(() => {
              void this.vm.openUrl(getContext(this) as common.UIAbilityContext, this.vm.forumUrl());
            })
            this.simpleRow($r('app.string.browse_our_faq_button'), () => {
              void this.vm.openUrl(getContext(this) as common.UIAbilityContext, this.vm.faqUrl());
            })
            if (this.vm.debugSettings) {
              this.simpleRow($r('app.string.preference_open_debug_settings'), () => {
                this.pathStack.pushPathByName('DebugSettingsPage', null);
              })
            }
            Divider()
            if (this.vm.networkDebugging) {
              Row() {
                Column() {
                  Text($r('app.string.track_network_requests')).fontSize(16)
                  Text($r('app.string.track_network_requests_description')).fontSize(12)
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.vm.tracking }).onChange((value: boolean) => {
                  if (value) { this.selectedPeriod = this.vm.retention; this.enableDialog = true; }
                  else { this.disableDialog = true; }
                })
              }.width('100%').padding({ left: 24, right: 24, top: 16, bottom: 16 })
              .bindSheet($$this.enableDialog, this.enableTracking(), { showClose: false, onDisappear: () => { this.enableDialog = false; } })
              if (this.vm.tracking) {
                if (this.vm.retention === 0) { Text($r('app.string.network_requests_retention_one_hour')).padding({ left: 24, right: 24, bottom: 8 }) }
                if (this.vm.retention === 1) { Text($r('app.string.network_requests_retention_one_day')).padding({ left: 24, right: 24, bottom: 8 }) }
                if (this.vm.retention === 2) { Text($r('app.string.network_requests_retention_one_week')).padding({ left: 24, right: 24, bottom: 8 }) }
                if (this.vm.retention === 3) { Text($r('app.string.network_requests_retention_until_cleared')).padding({ left: 24, right: 24, bottom: 8 }) }
                this.simpleRow($r('app.string.view_network_requests'), () => {
                  // UNWIRED: HelpActivity.kt:150 — Chucker has no migrated destination.
                })
              }
              Divider()
            }
            this.simpleRow($r('app.string.logs_button'), () => { this.pathStack.pushPathByName('AppLogViewerPage', null); })
            // TODO(data-layer): Supply the formatted installed application version.
            Text(this.vm.version).width('100%').padding(24)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).align(Alignment.TopStart)
        .bindSheet($$this.disableDialog, this.disableTracking(), { showClose: false, onDisappear: () => { this.disableDialog = false; } })
      }.width('100%').height('100%')
      // OVERLAY: SupportHelperDialog — integration must mount the shared overlay.
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}

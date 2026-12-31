import { loginShellJetpackStatsParams } from '../navigation/CommonRouteParams';
import { JetpackRestConnectionPageViewModel, JetpackStepStatus } from './viewmodel/JetpackRestConnectionPageViewModel';
import { SiteRouteParams } from '../sites/repository/SiteRepository';
import { AccountSessionStore } from '../persistence/AccountSessionStore';
import {
  clearJetpackLoginHandler,
  registerJetpackLoginHandler
} from '../plugins/jetpack/LoginShellJetpackContract';

@Builder
export function JetpackRestConnectionPageBuilder() {
  JetpackRestConnectionPage()
}

@ComponentV2
export struct JetpackRestConnectionPage {
  @Local vm: JetpackRestConnectionPageViewModel = new JetpackRestConnectionPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private titles: Resource[] = [
    $r('app.string.jetpack_rest_connection_step_login_wpcom'),
    $r('app.string.jetpack_rest_connection_step_install_jetpack'),
    $r('app.string.jetpack_rest_connection_step_connect_site'),
    $r('app.string.jetpack_rest_connection_step_connect_user'),
    $r('app.string.jetpack_rest_connection_step_finalize')
  ];
  private symbols: string[] = ['●', '⚙', '⌂', '●', '✓'];

  private statusText(status: JetpackStepStatus): Resource {
    if (status === 'inProgress') return $r('app.string.jetpack_rest_connection_status_in_progress');
    if (status === 'completed') return $r('app.string.jetpack_rest_connection_status_completed');
    if (status === 'failed') return this.vm.errorMessage;
    return $r('app.string.jetpack_rest_connection_status_not_started');
  }

  private close(): void {
    if (this.vm.active()) {
      AlertDialog.show({
        title: $r('app.string.jetpack_rest_connection_cancel_title'),
        message: $r('app.string.jetpack_rest_connection_cancel_message'),
        autoCancel: false,
        primaryButton: { value: $r('app.string.no'), action: () => {} },
        secondaryButton: { value: $r('app.string.yes'), action: () => this.pathStack.pop() }
      });
    } else {
      this.pathStack.pop();
    }
  }

  private start(): void {
    this.vm.start();
    if (this.vm.current === 0 && !AccountSessionStore.isSignedIn()) {
      registerJetpackLoginHandler((success: boolean) => {
        clearJetpackLoginHandler();
        if (success && AccountSessionStore.isSignedIn()) {
          this.vm.loginVerified();
        } else {
          this.vm.loginReturnedWithoutVerifiedToken();
        }
      });
      this.pathStack.pushPathByName('LoginShell', loginShellJetpackStatsParams());
    }
  }

  @Builder
  private step(index: number) {
    // FADE-BG-OK: JetpackRestConnectionScreen.kt applies alpha after background in rememberConnectionStepStyle.
    Row() {
      Text(this.symbols[index]).fontSize(24).width(24)
        .fontColor(this.vm.statuses[index] === 'inProgress' ? $r('app.color.yellow_90') : $r('app.color.gray_100'))
      Column({ space: 4 }) {
        Text(this.titles[index]).fontSize(16)
          .fontWeight(this.vm.current === index ? FontWeight.Bold : FontWeight.Normal)
        Text(this.statusText(this.vm.statuses[index])).fontSize(14)
          .fontColor(this.vm.statuses[index] === 'failed' ? $r('app.color.red_50') : $r('app.color.gray_70'))
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 16 })
      if (this.vm.statuses[index] === 'inProgress') {
        LoadingProgress().width(20).height(20)
      } else if (this.vm.statuses[index] === 'completed') {
        Text('✓').fontSize(20)
      } else if (this.vm.statuses[index] === 'failed') {
        Text('!').fontSize(20).fontColor($r('app.color.red_50'))
      }
    }
    .width('100%').padding(16).borderRadius(12)
    .backgroundColor(this.vm.statuses[index] === 'inProgress' ? $r('app.color.yellow_10') : $r('app.color.white'))
    .opacity(this.vm.statuses[index] === 'completed' ? 0.6 : 1)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('×').fontSize(24).width(48).height(48).textAlign(TextAlign.Center)
            .onClick(() => this.close())
          Text($r('app.string.jetpack_rest_connection_setup_title')).fontSize(20).layoutWeight(1)
        }.width('100%').height(56)
        Scroll() {
          Column({ space: 12 }) {
            ForEach([0, 1, 2, 3, 4], (index: number) => { this.step(index) }, (index: number) => index.toString())
          }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        if (this.vm.button !== '') {
          Button(this.vm.button === 'retry' ? $r('app.string.retry') :
            this.vm.button === 'done' ? $r('app.string.label_done_button') : $r('app.string.start'))
            .width('100%').onClick(() => {
              if (this.vm.button === 'done') this.pathStack.pop();
              else this.start();
            }).margin({ bottom: 16 }).padding({ left: 16, right: 16 })
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.start_window_background'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as SiteRouteParams;
      AccountSessionStore.hydrate().then(() => {
        this.vm.bindSite(params);
      });
    })
    .onBackPressed(() => { this.close(); return true; })
  }
}

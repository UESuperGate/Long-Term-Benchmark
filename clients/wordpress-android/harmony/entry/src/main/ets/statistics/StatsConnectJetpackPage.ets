import { common } from '@kit.AbilityKit';
import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { StatsConnectJetpackPageViewModel } from './viewmodel/StatsConnectJetpackPageViewModel';

@Builder
export function StatsConnectJetpackPageBuilder() {
  StatsConnectJetpackPage();
}

@ComponentV2
export struct StatsConnectJetpackPage {
  @Local private vm: StatsConnectJetpackPageViewModel = new StatsConnectJetpackPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats'), onNavigationIconClick: () => this.pathStack.pop() })
        Column({ space: 12 }) {
          Text(this.vm.siteUrl)
          Button($r('app.string.stats_widget_add')).enabled(this.vm.canInstall && this.vm.termsAccepted)
          Text($r('app.string.stats_widget_log_in_message')).onClick(() => {
            try {
              void (getContext(this) as common.UIAbilityContext).openLink('https://wordpress.com/tos/');
            } catch (_e) {
              // ignore
            }
          })
          Toggle({ type: ToggleType.Switch, isOn: this.vm.termsAccepted })
            .onChange((on: boolean) => this.vm.termsAccepted = on)
        }.padding(16)
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      void this.vm.initialize(context.pathInfo.param as Record<string, Object> | undefined);
    })
  }
}
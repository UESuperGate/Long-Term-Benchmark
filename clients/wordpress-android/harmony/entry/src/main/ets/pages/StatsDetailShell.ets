import { InsightsDetailPage } from '../statistics/InsightsDetailPage';
import { StatsDetailPage } from '../statistics/StatsDetailPage';

let statsDetailShellSwitch: ((name: string) => void) | undefined;
export function switchStatsDetailShell(name: string): void { statsDetailShellSwitch?.(name); }

@Builder
export function StatsDetailShellBuilder() {
  StatsDetailShell()
}

@ComponentV2
export struct StatsDetailShell {
  @Local active: string = 'InsightsDetailPage';
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    statsDetailShellSwitch = (next: string) => this.switchTo(next);
    
  }

  aboutToDisappear(): void {
    statsDetailShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (["InsightsDetailPage","StatsDetailPage"].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  build() {
    NavDestination() {
      Column() {
      Column() {
        if (this.active === 'InsightsDetailPage') {
          InsightsDetailPage()
        } else if (this.active === 'StatsDetailPage') {
          StatsDetailPage()
        }
      }
      .layoutWeight(1)
      .width('100%')
      }
      .width("100%")
      .height("100%")
    }
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const requested: string = String(ctx.pathInfo.param ?? "");
      if (requested) this.switchTo(requested);
    })
    .hideTitleBar(true)
    .backgroundColor($r('app.color.start_window_background'))
  }
}

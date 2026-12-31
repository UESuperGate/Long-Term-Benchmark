import { BlazeOverlayPage } from '../promotion/BlazeOverlayPage';
import { BlazePromoteWebViewPage } from '../promotion/BlazePromoteWebViewPage';

let blazePromoteShellSwitch: ((name: string) => void) | undefined;
export function switchBlazePromoteShell(name: string): void { blazePromoteShellSwitch?.(name); }

@Builder
export function BlazePromoteShellBuilder() {
  BlazePromoteShell()
}

@ComponentV2
export struct BlazePromoteShell {
  @Local active: string = 'BlazeOverlayPage';
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    blazePromoteShellSwitch = (next: string) => this.switchTo(next);
    
  }

  aboutToDisappear(): void {
    blazePromoteShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (["BlazeOverlayPage","BlazePromoteWebViewPage"].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  build() {
    NavDestination() {
      Column() {
      Column() {
        if (this.active === 'BlazeOverlayPage') {
          BlazeOverlayPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'BlazePromoteWebViewPage') {
          BlazePromoteWebViewPage({ onNavigate: (next: string) => this.switchTo(next) })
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

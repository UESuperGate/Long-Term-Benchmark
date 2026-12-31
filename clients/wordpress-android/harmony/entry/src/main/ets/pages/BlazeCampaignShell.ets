import { CampaignDetailPage } from '../promotion/CampaignDetailPage';
import { CampaignListingPage } from '../promotion/CampaignListingPage';

let blazeCampaignShellSwitch: ((name: string) => void) | undefined;
export function switchBlazeCampaignShell(name: string): void { blazeCampaignShellSwitch?.(name); }

@Builder
export function BlazeCampaignShellBuilder() {
  BlazeCampaignShell()
}

@ComponentV2
export struct BlazeCampaignShell {
  @Local active: string = 'CampaignListingPage';
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    blazeCampaignShellSwitch = (next: string) => this.switchTo(next);
    
  }

  aboutToDisappear(): void {
    blazeCampaignShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (["CampaignDetailPage","CampaignListingPage"].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  build() {
    NavDestination() {
      Column() {
      Column() {
        if (this.active === 'CampaignDetailPage') {
          CampaignDetailPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'CampaignListingPage') {
          CampaignListingPage({ onNavigate: (next: string) => this.switchTo(next) })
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

import { SiteCreationDomainsPage } from '../sites/SiteCreationDomainsPage';
import { SiteCreationPlansPage } from '../sites/SiteCreationPlansPage';
import { SiteCreationPreviewPage } from '../sites/SiteCreationPreviewPage';
import { SiteCreationProgressPage } from '../sites/SiteCreationProgressPage';
import { SiteCreationSiteNamePage } from '../sites/SiteCreationSiteNamePage';
import { HomePagePickerPage } from '../sites/HomePagePickerPage';
import { SiteCreationIntentsPage } from '../sites/SiteCreationIntentsPage';

let siteCreationShellSwitch: ((name: string) => void) | undefined;
export function switchSiteCreationShell(name: string): void { siteCreationShellSwitch?.(name); }

@Builder
export function SiteCreationShellBuilder() {
  SiteCreationShell()
}

@ComponentV2
export struct SiteCreationShell {
  @Local active: string = 'SiteCreationSiteNamePage';
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    siteCreationShellSwitch = (next: string) => this.switchTo(next);
    
  }

  aboutToDisappear(): void {
    siteCreationShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (["SiteCreationDomainsPage","SiteCreationPlansPage","SiteCreationPreviewPage","SiteCreationProgressPage","SiteCreationSiteNamePage","HomePagePickerPage","SiteCreationIntentsPage"].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  build() {
    NavDestination() {
      Column() {
      Column() {
        if (this.active === 'SiteCreationDomainsPage') {
          SiteCreationDomainsPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'SiteCreationPlansPage') {
          SiteCreationPlansPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'SiteCreationPreviewPage') {
          SiteCreationPreviewPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'SiteCreationProgressPage') {
          SiteCreationProgressPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'SiteCreationSiteNamePage') {
          SiteCreationSiteNamePage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'HomePagePickerPage') {
          HomePagePickerPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'SiteCreationIntentsPage') {
          SiteCreationIntentsPage({ onNavigate: (next: string) => this.switchTo(next) })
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

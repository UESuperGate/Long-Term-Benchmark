import { DomainRegistrationResultPage } from '../sites/DomainRegistrationResultPage';
import { DomainSuggestionsPage } from '../sites/DomainSuggestionsPage';

let domainRegistrationShellSwitch: ((name: string) => void) | undefined;
export function switchDomainRegistrationShell(name: string): void { domainRegistrationShellSwitch?.(name); }

@Builder
export function DomainRegistrationShellBuilder() {
  DomainRegistrationShell()
}

@ComponentV2
export struct DomainRegistrationShell {
  @Local active: string = 'DomainSuggestionsPage';
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    domainRegistrationShellSwitch = (next: string) => this.switchTo(next);
    
  }

  aboutToDisappear(): void {
    domainRegistrationShellSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (["DomainRegistrationResultPage","DomainSuggestionsPage"].includes(next)) {
      this.active = next;
    } else {
      this.pathStack.pushPathByName(next, null);
    }
  }

  build() {
    NavDestination() {
      Column() {
      Column() {
        if (this.active === 'DomainRegistrationResultPage') {
          DomainRegistrationResultPage({ onNavigate: (next: string) => this.switchTo(next) })
        } else if (this.active === 'DomainSuggestionsPage') {
          // Shell should pass DomainSuggestionsPageViewModel.runSearch callbacks from the shared VM.
          DomainSuggestionsPage({ onNavigate: (next: string) => this.switchTo(next) })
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

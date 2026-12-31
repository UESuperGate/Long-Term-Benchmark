import { PurchaseDomainScreen } from './components/DomainManagementPage/PurchaseDomainScreen';
import { PurchaseDomainPageViewModel, PurchaseDomainParams } from './viewmodel/PurchaseDomainPageViewModel';

@Builder
export function PurchaseDomainPageBuilder() { PurchaseDomainPage() }

@ComponentV2
export struct PurchaseDomainPage {
  @Local private vm: PurchaseDomainPageViewModel = new PurchaseDomainPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private chooseSite(): void {
    this.pathStack.pushPathByName('ChooseSitePage', {}, (info: PopInfo) => {
      if (info.result) { this.vm.submit(true); }
    });
  }

  build() {
    NavDestination() {
      PurchaseDomainScreen({
        state: this.vm.state,
        onNewDomain: () => this.vm.submit(false),
        onExistingSite: () => this.chooseSite(),
        onRetry: () => this.vm.retry(),
        onBack: () => this.pathStack.pop()
      })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.background_color'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as PurchaseDomainParams;
      if (params) { this.vm.initialize(params); }
    })
  }
}

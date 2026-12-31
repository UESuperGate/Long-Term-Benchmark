import { PurchaseDomainRouteParams } from '../navigation/CommonRouteParams';
import { common } from '@kit.AbilityKit';
import { DomainsSearchTextField, ErrorScreen, PendingGhostStrip } from './components/DomainManagementPage/DomainsShared';
import { NewDomainSearchPageViewModel, ProposedSearchDomain } from './viewmodel/NewDomainSearchPageViewModel';

@Builder
export function NewDomainSearchPageBuilder() { NewDomainSearchPage() }

@ComponentV2
export struct NewDomainSearchPage {
  @Local private vm: NewDomainSearchPageViewModel = new NewDomainSearchPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private openDomain(item: ProposedSearchDomain): void {
    const params: PurchaseDomainRouteParams = {
      picked_product_id: item.productId,
      picked_domain_key: item.domain,
      picked_domain_privacy: item.supportsPrivacy
    };
    this.pathStack.pushPathByName('PurchaseDomainPage', params);
  }

  private transferDomain(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    context.startAbility({ action: 'ohos.want.action.viewData',
      uri: 'https://wordpress.com/setup/domain-transfer/intro' }).catch(() => {});
  }

  @Builder
  domainRow(item: ProposedSearchDomain) {
    Column({ space: 4 }) {
      Row() {
        Text(item.domain.substring(0, item.domain.indexOf('.') >= 0 ? item.domain.indexOf('.') : item.domain.length))
          .fontSize(16)
        if (item.domain.indexOf('.') >= 0) {
          Text(item.domain.substring(item.domain.indexOf('.'))).fontSize(16).fontWeight(FontWeight.Bold)
        }
      }
      Row({ space: 4 }) {
        if (item.salePrice.length > 0) {
          Text($r('app.string.new_domain_search_screen_list_item_sale_price', item.salePrice))
            .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.jetpack_green_50'))
        }
        Text($r('app.string.new_domain_search_screen_list_item_regular_price', item.price))
          .fontSize(14).decoration({ type: item.salePrice.length > 0 ? TextDecorationType.LineThrough : TextDecorationType.None })
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding(16).onClick(() => this.openDomain(item))
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24')).width(24).height(24)
            .accessibilityText($r('app.string.navigate_back_desc'))
            .accessibilityDescription($r('app.string.navigate_back_desc')).onClick(() => this.pathStack.pop())
          Text($r('app.string.new_domain_search_screen_title')).fontSize(20).fontWeight(FontWeight.Medium)
            .margin({ left: 24 }).layoutWeight(1)
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        DomainsSearchTextField({ value: this.vm.query, inputEnabled: true,
          placeholder: $r('app.string.new_domain_search_screen_input_placeholder'),
          onValueChange: (value: string) => this.vm.onSearchQueryChanged(value) })
        if (this.vm.state === 'loading') {
          Column() {
            ForEach([0, 1], (i: number) => {
              Column({ space: 4 }) {
                PendingGhostStrip({ stripWidth: 100 })
                Row({ space: 4 }) { PendingGhostStrip({ stripWidth: 150 }); PendingGhostStrip({ stripWidth: 80 }) }
              }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
            }, (i: number) => `${i}`)
          }.layoutWeight(1).width('100%')
        } else if (this.vm.state === 'error') {
          Column() {
            ErrorScreen({ title: $r('app.string.new_domain_search_screen_error_title'),
              description: $r('app.string.domain_management_error_subtitle'), onRefresh: () => this.vm.search() })
          }.layoutWeight(1).width('100%')
        } else {
          List() {
            ForEach(this.vm.domains, (item: ProposedSearchDomain) => {
              ListItem() { this.domainRow(item) }
            }, (item: ProposedSearchDomain) => `${item.productId}:${item.domain}:${item.price}:${item.salePrice}:${item.supportsPrivacy}`)
          }.layoutWeight(1).width('100%')
        }
        Column({ space: 8 }) {
          Text($r('app.string.new_domain_search_screen_transfer_domain_description')).fontSize(14)
          Button($r('app.string.new_domain_search_screen_transfer_domain_button'))
            .onClick(() => this.transferDomain())
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.background_color'))
      .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
      .onDisAppear(() => this.vm.dispose())
  }
}

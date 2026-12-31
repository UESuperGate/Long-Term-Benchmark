import { ThreatDetailsRouteParams } from '../navigation/CommonRouteParams';
import { ScanHistoryPageViewModel, ScanHistoryParams, ScanHistoryThreat } from './viewmodel/ScanHistoryPageViewModel';
import { FullscreenErrorWithRetry } from './components/ScanHistoryPage/FullscreenErrorWithRetry';

@Builder
export function ScanHistoryPageBuilder() { ScanHistoryPage() }

@ComponentV2
export struct ScanHistoryPage {
  @Local private vm: ScanHistoryPageViewModel = new ScanHistoryPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder private tab(label: Resource, index: number) {
    Column() {
      Text(label).fontWeight(this.vm.selectedTab === index ? FontWeight.Bold : FontWeight.Normal)
        .layoutWeight(1).textAlign(TextAlign.Center).onClick(() => this.vm.selectTab(index))
      if (this.vm.selectedTab === index) { Divider().strokeWidth(2).color($r('app.color.colorPrimary')) }
    }.height(48).padding({ left: 16, right: 16 })
  }

  @Builder private threatRow(item: ScanHistoryThreat) {
    Column() {
      Row({ space: 16 }) {
        Image(item.status === 'fixed' ? $r('app.media.ic_shield_tick_white') : $r('app.media.ic_notice_outline_white_24dp'))
          .width(40).height(40).padding(8).borderRadius(20).backgroundColor($r('app.color.gray_50'))
        Column({ space: 4 }) {
          Text(item.header).width('100%')
          Text(item.subHeader).width('100%').fontSize(14)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').padding(16).onClick(() => {
        const nav: ThreatDetailsRouteParams = { siteId: this.vm.siteId, threatId: String(item.id) };
        this.pathStack.pushPathByName('ThreatDetailsPage', nav);
      })
      Divider()
    }.width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.abc_ic_ab_back_material')).width(48).height(48).padding(12).onClick(() => this.pathStack.pop())
          Text($r('app.string.scan_history')).fontSize(20).layoutWeight(1)
        }.width('100%').height(56)
        if (this.vm.state === 'offline' || this.vm.state === 'error') {
          FullscreenErrorWithRetry({
            title: this.vm.state === 'offline' ? $r('app.string.scan_history_no_connection') : $r('app.string.scan_history_request_failed'),
            onRetry: () => this.vm.retry()
          }).layoutWeight(1)
        } else {
          Scroll() {
            Row() {
              this.tab($r('app.string.scan_history_all_threats_tab'), 0)
              this.tab($r('app.string.scan_history_fixed_threats_tab'), 1)
              this.tab($r('app.string.scan_history_ignored_threats_tab'), 2)
            }
          }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.Start)
          if (this.vm.state === 'loading') {
            List() {
              ForEach([0,1,2,3,4,5,6,7,8,9], (index: number) => {
                ListItem() { Row({ space: 16 }) {
                  Circle().width(40).height(40).fill($r('app.color.gray_30'))
                  Column({ space: 8 }) {
                    Blank().height(12).width('100%').backgroundColor($r('app.color.gray_30'))
                    Blank().height(12).width('70%').backgroundColor($r('app.color.gray_30'))
                  }.layoutWeight(1)
                }.padding(16).width('100%') }
              }, (index: number) => index.toString())
            }.layoutWeight(1).width('100%')
          } else if (this.vm.filtered().length === 0) {
            // TODO(data-layer): Replace with shared ActionableEmptyView when its owner supplies it.
            Column({ space: 16 }) {
              Image($r('app.media.img_illustration_empty_results_216dp')).width(216).height(216)
              Text($r('app.string.scan_history_no_threats_found')).textAlign(TextAlign.Center)
            }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else {
            List() {
              ForEach(this.vm.filtered(), (item: ScanHistoryThreat, index: number) => {
                ListItem() {
                  Column() {
                    if (this.vm.showDate(index, this.vm.filtered())) {
                      Text(item.firstDetectedDate).width('100%').padding({ left: 16, top: 16, bottom: 8 })
                    }
                    this.threatRow(item)
                  }.width('100%')
                }
              }, (item: ScanHistoryThreat) => `${item.id}-${item.header}-${item.subHeader}-${item.status}-${item.firstDetectedDate}`)
            }.layoutWeight(1).width('100%')
          }
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize((ctx.pathInfo.param ?? {}) as ScanHistoryParams);
    })
  }
}

import { HistoryDetailContainerContent } from './HistoryDetailContainerPage';
import { HistoryDetailArguments, HistoryRevision } from './model/HistoryDetailContainerPage/HistoryRevision';
import { HistoryDetailLoadParams, HistoryDetailPageViewModel } from './viewmodel/HistoryDetailPageViewModel';

@Builder
export function HistoryDetailPageBuilder() { HistoryDetailPage() }

@ComponentV2
export struct HistoryDetailPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: HistoryDetailPageViewModel = new HistoryDetailPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.abc_ic_ab_back_material')).width(48).height(48).padding(12)
            .onClick(() => { this.pathStack.pop(); })
          Text($r('app.string.history_detail_title')).layoutWeight(1).fontSize(20)
        }.width('100%')
        HistoryDetailContainerContent({
          revisions: this.vm.revisions,
          currentRevisionId: this.vm.currentRevisionId,
          onLoad: (revision: HistoryRevision) => {
            this.vm.loadSelectedRevision(revision);
            this.pathStack.pop(revision);
          }
        }).layoutWeight(1)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const args = ctx.pathInfo.param as HistoryDetailLoadParams;
      void this.vm.configure(args ?? { revisions: [], currentRevisionId: 0 });
    })
  }
}

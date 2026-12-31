import { common } from '@kit.AbilityKit';
import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { MostViewedDetailPageViewModel, MostViewedParams, MostViewedRow } from './viewmodel/MostViewedDetailPageViewModel';

@Builder
export function MostViewedDetailPageBuilder() {
  MostViewedDetailPage();
}

@ComponentV2
export struct MostViewedDetailPage {
  @Local private vm: MostViewedDetailPageViewModel = new MostViewedDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({
          title: this.vm.screenTitle.length > 0 ? this.vm.screenTitle : $r('app.string.stats_posts_and_pages'),
          onNavigationIconClick: () => this.pathStack.pop()
        })
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(40).height(40) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error' || this.vm.state === 'auth_error') {
          Column({ space: 16 }) {
            Text($r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            if (this.vm.state === 'auth_error') {
              Button('WP Admin').onClick(() => {
                try {
                  void (getContext(this) as common.UIAbilityContext).openLink(this.vm.adminUrl);
                } catch (_e) {
                  // ignore
                }
              })
            } else {
              Button($r('app.string.retry')).onClick(() => void this.vm.retry())
            }
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column({ space: 8 }) {
              Text(this.vm.totalViewsText).fontSize(24).fontWeight(FontWeight.Bold)
              if (this.vm.dateLabel.length > 0) { Text(this.vm.dateLabel).fontSize(12) }
              ForEach(this.vm.rows, (row: MostViewedRow) => {
                Column({ space: 4 }) {
                  Row() {
                    Text(row.rank.toString()).width(28)
                    Text(row.title).layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(row.viewsText).fontWeight(FontWeight.Bold)
                  }.width('100%').padding({ top: 8, bottom: 8 })
                  Row().width(`${row.barPercent}%`).height(4).backgroundColor($r('app.color.colorPrimary')).opacity(0.35)
                }.width('100%')
              }, (row: MostViewedRow) => `${row.rank}:${row.postId}:${row.viewsText}`)
            }.width('100%').padding(16)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as MostViewedParams | undefined);
    })
  }
}
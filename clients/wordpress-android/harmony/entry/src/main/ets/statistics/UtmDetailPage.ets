import { common } from '@kit.AbilityKit';
import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { UtmDetailPageViewModel, UtmDetailParams, UtmDisplayRow, UtmPostDisplayRow } from './viewmodel/UtmDetailPageViewModel';

@Builder
export function UtmDetailPageBuilder() {
  UtmDetailPage();
}

@ComponentV2
export struct UtmDetailPage {
  @Local private vm: UtmDetailPageViewModel = new UtmDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private async openAdmin(): Promise<void> {
    if (this.vm.adminUrl.length === 0) {
      return;
    }
    try {
      await (getContext(this) as common.UIAbilityContext).openLink(this.vm.adminUrl);
    } catch (_e) {
      // ignore
    }
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_utm_title'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.vm.state === 'loading') {
          Column({ space: 12 }) {
            ForEach([0, 1, 2, 3, 4, 5, 6, 7], () => {
              Row().width('100%').height(24).backgroundColor($r('app.color.colorPrimary')).opacity(0.12)
            })
          }.width('100%').padding(16)
        } else if (this.vm.state === 'error' || this.vm.state === 'auth_error') {
          Column({ space: 16 }) {
            Text(this.vm.errorMessage.length > 0 ? this.vm.errorMessage : $r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            if (this.vm.state === 'auth_error') {
              Button('WP Admin').onClick(() => void this.openAdmin())
            } else {
              Button($r('app.string.retry')).onClick(() => void this.vm.retry())
            }
          }.width('100%').layoutWeight(1).padding(16).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'empty') {
          Column() {
            Text($r('app.string.stats_no_data_yet')).textAlign(TextAlign.Center)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column({ space: 12 }) {
              Row() {
                Text(this.vm.totalViewsText).fontSize(28).fontWeight(FontWeight.Bold)
                Text($r('app.string.stats_views')).margin({ left: 8 })
              }
              if (this.vm.dateRange.length > 0) {
                Text(this.vm.dateRange).fontSize(12)
              }
              ForEach(this.vm.items, (row: UtmDisplayRow, index: number) => {
                Column({ space: 4 }) {
                  Row() {
                    Text((index + 1).toString()).width(24)
                    Text(row.name).layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (row.posts.length > 0) {
                      Text(row.expanded ? '⌃' : '⌄').margin({ right: 4 })
                    }
                    Text(row.viewsText).fontWeight(FontWeight.Bold)
                  }.width('100%').padding(12).onClick(() => this.vm.toggle(index))
                  Row().width(`${row.barPercent}%`).height(4).backgroundColor($r('app.color.colorPrimary')).opacity(0.4)
                  if (row.expanded) {
                    ForEach(row.posts, (post: UtmPostDisplayRow) => {
                      Row() {
                        Text(post.title).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                        Text(post.viewsText).margin({ left: 8 })
                      }.width('100%').padding({ left: 36, right: 12, top: 4, bottom: 4 })
                    }, (post: UtmPostDisplayRow, postIndex: number) => `${postIndex}:${post.title}:${post.views}`)
                  }
                }.width('100%')
              }, (row: UtmDisplayRow, index: number) => `${index}:${row.name}:${row.views}:${row.expanded}`)
            }.width('100%').padding(16)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as UtmDetailParams | undefined);
    })
  }
}
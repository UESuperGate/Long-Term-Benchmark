import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { EmailListRow, EmailsDetailPageViewModel, EmailsDetailRouteParams } from './viewmodel/EmailsDetailPageViewModel';

@Builder
export function EmailsDetailPageBuilder() {
  EmailsDetailPage();
}

@ComponentV2
export struct EmailsDetailPage {
  @Local private vm: EmailsDetailPageViewModel = new EmailsDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  @Builder
  private listHeader() {
    Row() {
      Text($r('app.string.stats_emails_latest_header')).layoutWeight(1)
      Text($r('app.string.stats_emails_opens_header')).width(56).textAlign(TextAlign.Center)
      Text($r('app.string.stats_emails_clicks_header')).width(56).textAlign(TextAlign.Center)
    }.width('100%').padding({ left: 16, right: 16, bottom: 8 })
  }

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({
          title: $r('app.string.stats_subscribers_emails'),
          onNavigationIconClick: () => this.pathStack.pop()
        })
        if (this.vm.state === 'loading') {
          Column() {
            LoadingProgress().width(40).height(40)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error') {
          Column({ space: 16 }) {
            Text($r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            Button($r('app.string.retry')).onClick(() => void this.vm.retry())
          }.width('100%').layoutWeight(1).padding(16).justifyContent(FlexAlign.Center)
        } else {
          List({ space: 4 }) {
            ListItem() {
              this.listHeader()
            }
            ForEach(this.vm.items, (item: EmailListRow, index: number) => {
              ListItem() {
                Row() {
                  Text(item.title).layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(item.opensText).width(56).textAlign(TextAlign.Center)
                  Text(item.clicksText).width(56).textAlign(TextAlign.Center)
                    .opacity(item.opensText === '-' || item.clicksText === '-' ? 0.55 : 1)
                }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
              }
            }, (item: EmailListRow, index: number) => `${index}:${item.title}:${item.opensText}:${item.clicksText}`)
          }.width('100%').layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.vm.initialize(context.pathInfo.param as EmailsDetailRouteParams | undefined);
    })
  }
}
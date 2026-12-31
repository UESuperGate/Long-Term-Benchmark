import { common } from '@kit.AbilityKit';
import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { AuthorDetailItem, AuthorsDetailPageViewModel, AuthorsDetailParams } from './viewmodel/AuthorsDetailPageViewModel';

@Builder
export function AuthorsDetailPageBuilder() {
  AuthorsDetailPage()
}

@ComponentV2
export struct AuthorsDetailPage {
  @Local private viewModel: AuthorsDetailPageViewModel = new AuthorsDetailPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({
          title: $r('app.string.stats_authors_title'),
          onNavigationIconClick: () => this.pathStack.pop()
        })
        if (this.viewModel.state === 'loading') {
          Column() { LoadingProgress().width(40).height(40) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.viewModel.state === 'error' || this.viewModel.state === 'auth_error') {
          Column({ space: 16 }) {
            Text($r('app.string.stats_error_api')).textAlign(TextAlign.Center)
            if (this.viewModel.state === 'auth_error') {
              Button($r('app.string.my_site_btn_wp_admin')).onClick(() => {
                if (this.viewModel.adminUrl.length > 0) {
                  const ctx = getContext(this) as common.UIAbilityContext;
                  void ctx.openLink(this.viewModel.adminUrl);
                }
              })
            } else {
              Button($r('app.string.retry')).onClick(() => this.viewModel.load())
            }
          }.width('100%').layoutWeight(1).padding(16)
            .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
        } else {
          Scroll() {
            Column({ space: 4 }) {
              Row() {
                Column() {
                  Text($r('app.string.stats_views')).fontWeight(FontWeight.Medium)
                  Text(this.viewModel.dateRange).fontSize(12)
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                Column() {
                  Text(this.viewModel.totalViews.toLocaleString()).fontSize(28).fontWeight(FontWeight.Bold)
                  if (this.viewModel.totalChange !== 0) {
                    Text(this.viewModel.changeText(this.viewModel.totalChange, this.viewModel.totalChangePercent))
                      .fontSize(12)
                  }
                }.alignItems(HorizontalAlign.End)
              }.width('100%').justifyContent(FlexAlign.Start).padding(16).borderRadius(12)
              Blank().height(12)
              Row() {
                Text($r('app.string.stats_authors_author_header')).layoutWeight(1)
                Text($r('app.string.stats_views'))
              }.width('100%').justifyContent(FlexAlign.Start)
              Blank().height(4)
              ForEach(this.viewModel.authors, (author: AuthorDetailItem, index: number) => {
                Stack({ alignContent: Alignment.Start }) {
                  Row() {}
                    .width(`${this.viewModel.barPercent(author.views)}%`)
                    .height(64).backgroundColor($r('app.color.colorPrimary')).opacity(0.08)
                    .hitTestBehavior(HitTestMode.None)
                  Row() {
                    Text((index + 1).toString()).width(32)
                    if (author.avatarUrl) {
                      Image(author.avatarUrl).width(40).height(40).borderRadius(20)
                    } else {
                      Image($r('app.media.ic_person_outlined')).width(40).height(40).padding(8).borderRadius(20)
                    }
                    Text(author.name).layoutWeight(1).padding({ left: 12, right: 12 })
                    Column() {
                      Text(author.views.toLocaleString()).fontWeight(FontWeight.Bold)
                      if (author.change !== 0) {
                        Text(this.viewModel.changeText(author.change, author.changePercent)).fontSize(12)
                      }
                    }.alignItems(HorizontalAlign.End)
                  }.width('100%').justifyContent(FlexAlign.Start).padding({ left: 16, right: 16, top: 12, bottom: 12 })
                }.width('100%').height(64).borderRadius(8).clip(true)
              }, (author: AuthorDetailItem, index: number) => `${index}:${author.name}:${author.views}:${author.change}:${author.changePercent}:${author.avatarUrl}`)
            }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, top: 8, bottom: 16 })
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.viewModel.initialize(context.pathInfo.param as AuthorsDetailParams | undefined);
    })
  }
}

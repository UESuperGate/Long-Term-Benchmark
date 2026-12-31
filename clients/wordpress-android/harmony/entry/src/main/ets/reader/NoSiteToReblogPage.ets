import { switchMainTab } from '../pages/MainShell';

@Builder
export function NoSiteToReblogPageBuilder() {
  NoSiteToReblogPage()
}

@ComponentV2
export struct NoSiteToReblogPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private landscape: boolean = false;

  private manageBlogs(): void {
    // Android launches WPMainActivity with NEW_TASK | CLEAR_TASK and selects My Site.
    switchMainTab('MySitePage');
    this.pathStack.clear();
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button({ type: ButtonType.Normal }) {
            Image($r('app.media.ic_arrow_back_black_24')).width(24).height(24)
          }
          .width(56).height(56)
          .backgroundColor(Color.Transparent)
          .accessibilityText($r('app.string.reader_label_toolbar_back'))
          .accessibilityDescription($r('app.string.reader_label_toolbar_back'))
          .onClick(() => this.pathStack.pop())
        }.width('100%').height(56)

        Scroll() {
          Column() {
            if (!this.landscape) {
              Image($r('app.media.illustration_reader_empty'))
                .width(239).height(138).objectFit(ImageFit.Contain)
                .margin({ top: 16, bottom: 16 })
                .accessibilityDescription($r('app.string.content_description_empty_view'))
            }
            Text($r('app.string.reader_no_blog_to_reblog_title'))
              .fontSize(20).textAlign(TextAlign.Center)
              .constraintSize({ maxWidth: 440 })
              .margin({ bottom: 8, left: 30, right: 30 })
            Text($r('app.string.reader_no_blog_to_reblog_detail'))
              .fontSize(16).textAlign(TextAlign.Center)
              .constraintSize({ maxWidth: 440 })
              .margin({ bottom: 16, left: 30, right: 30 })
            Button($r('app.string.reader_no_blog_to_reblog_action'))
              .padding({ left: 24, right: 24 })
              .margin({ bottom: 16, left: 30, right: 30 })
              .onClick(() => this.manageBlogs())
          }.width('100%').alignItems(HorizontalAlign.Center)
        }
        .width('100%').layoutWeight(1).align(Alignment.Center)
      }
      .width('100%').height('100%')
      .onAreaChange((_oldArea: Area, newArea: Area) => {
        this.landscape = Number(newArea.width) > Number(newArea.height);
      })
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}

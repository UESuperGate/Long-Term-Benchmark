import { MediaPreviewArguments, MediaPreviewPageViewModel } from './viewmodel/MediaPreviewPageViewModel';
import { MediaPreviewContent } from './MediaPreviewPage2';

@Builder
export function MediaPreviewPageBuilder() {
  MediaPreviewPage()
}

@ComponentV2
export struct MediaPreviewPage {
  @Local private model: MediaPreviewPageViewModel = new MediaPreviewPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private hideTimer: number = -1;
  private finishTimer: number = -1;

  private showToolbar(): void {
    this.model.toolbarVisible = true;
    clearTimeout(this.hideTimer);
    this.hideTimer = setTimeout(() => { this.model.toolbarVisible = false; }, 3000);
  }

  aboutToDisappear(): void {
    clearTimeout(this.hideTimer);
    clearTimeout(this.finishTimer);
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.model.missing) {
          Text($r('app.string.error_media_not_found')).fontColor($r('app.color.white'))
            .width('100%').height('100%').textAlign(TextAlign.Center)
        } else {
          Swiper() {
            ForEach(this.model.items, (item: string, index: number) => {
              // TODO(data-layer): resolve media IDs to URLs and metadata from MediaStore.
              MediaPreviewContent({
                uri: this.model.multiIds ? (index === this.model.initialIndex ? this.model.contentUri : '') : item,
                title: this.model.title,
                videoThumbnail: this.model.videoThumbnail,
                autoplay: (this.model.multiIds || this.model.items.length === 1) && index === this.model.initialIndex,
                onMediaTapped: () => { this.showToolbar(); }
              })
            }, (item: string, index: number) => `${index}:${item}`)
          }
          .index(this.model.index).indicator(false).loop(false).width('100%').height('100%')
          .onChange((index: number) => { this.model.index = index; this.showToolbar(); })
        }
        if (this.model.toolbarVisible && !this.model.missing) {
          Row() {
            Button('‹').fontColor($r('app.color.white')).backgroundColor(Color.Transparent)
              .onClick(() => { this.pathStack.pop(); })
            if (this.model.items.length > 1) {
              Text($r('app.string.media_preview_title', this.model.index + 1, this.model.items.length))
                .fontColor($r('app.color.white'))
            }
          }
          .width('100%').height(56).backgroundColor($r('app.color.black_translucent_40'))
          .hitTestBehavior(HitTestMode.Transparent)
        }
      }.width('100%').height('100%').backgroundColor($r('app.color.black'))
    }
    .hideTitleBar(true)
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      await this.model.initialize((ctx.pathInfo.param ?? {}) as MediaPreviewArguments);
      if (this.model.missing) {
        this.finishTimer = setTimeout(() => { this.pathStack.pop(); }, 1500);
      } else {
        this.showToolbar();
      }
    })
  }
}

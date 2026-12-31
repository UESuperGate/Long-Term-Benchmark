export interface MediaPreviewFragmentArguments {
  content_uri?: string;
  title?: string;
  autoplay?: boolean;
  video_thumb?: string;
}

@ComponentV2
export struct MediaPreviewContent {
  @Param uri: string = '';
  @Param title: string = '';
  @Param autoplay: boolean = false;
  @Param videoThumbnail: string = '';
  @Event onMediaTapped: () => void = () => {};
  @Local private loading: boolean = true;
  @Local private failed: boolean = false;

  private isVideo(): boolean {
    return /\.(mp4|m4v|mov|webm|3gp|mkv)(\?.*)?$/i.test(this.uri);
  }

  private isAudio(): boolean {
    return /\.(mp3|m4a|aac|wav|ogg|opus|flac)(\?.*)?$/i.test(this.uri);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.isVideo()) {
        Video({ src: this.uri, previewUri: this.videoThumbnail })
          .width('100%').height('100%').objectFit(ImageFit.Contain)
          .autoPlay(this.autoplay).controls(true)
          .onPrepared(() => { this.loading = false; })
          .onError(() => { this.loading = false; this.failed = true; })
          .onClick(() => { this.onMediaTapped(); })
      } else if (this.isAudio()) {
        Stack({ alignContent: Alignment.Center }) {
          Image($r('app.media.media_settings_background')).width('100%').height('100%').objectFit(ImageFit.Cover)
            .hitTestBehavior(HitTestMode.None)
          Column() {
            if (this.title.length > 0) {
              Text(this.title).fontSize(24).fontWeight(FontWeight.Bold).fontColor($r('app.color.white'))
                .textAlign(TextAlign.Center).margin({ bottom: 12 })
            }
            Image($r('app.media.ic_audio_white_24dp')).width(128).height(128)
              .fillColor($r('app.color.neutral_30')).accessibilityText($r('app.string.media_preview_audio_desc'))
              .accessibilityDescription($r('app.string.media_preview_audio_desc'))
          }.alignItems(HorizontalAlign.Center)
          Column() {
            Blank().layoutWeight(1)
            Video({ src: this.uri }).width('100%').height(56).autoPlay(this.autoplay).controls(true)
              .onPrepared(() => { this.loading = false; })
              .onError(() => { this.loading = false; this.failed = true; })
          }.height('100%').width('100%')
        }.height('100%').width('100%').onClick(() => { this.onMediaTapped(); })
      } else if (this.uri.length > 0) {
        Image(this.uri).width('100%').height('100%').objectFit(ImageFit.Contain)
          .accessibilityText($r('app.string.media_preview_desc'))
          .accessibilityDescription($r('app.string.media_preview_desc'))
          .onComplete(() => { this.loading = false; this.failed = false; })
          .onError(() => { this.loading = false; this.failed = true; })
          .onClick(() => { this.onMediaTapped(); })
      }
      if (this.failed || this.uri.length === 0) {
        Text($r('app.string.error_media_load')).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.white')).hitTestBehavior(HitTestMode.None)
      } else if (this.loading) {
        LoadingProgress().hitTestBehavior(HitTestMode.None)
      }
    }.height('100%').width('100%')
  }
}

@Builder
export function MediaPreviewPage2Builder() { MediaPreviewPage2() }

@ComponentV2
export struct MediaPreviewPage2 {
  @Local private uri: string = '';
  @Local private title: string = '';
  @Local private autoplay: boolean = false;
  @Local private thumbnail: string = '';

  build() {
    NavDestination() {
      MediaPreviewContent({ uri: this.uri, title: this.title, autoplay: this.autoplay, videoThumbnail: this.thumbnail })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.black'))
    .onReady((context: NavDestinationContext) => {
      const args = (context.pathInfo.param ?? {}) as MediaPreviewFragmentArguments;
      this.uri = args.content_uri ?? '';
      this.title = args.title ?? '';
      this.autoplay = args.autoplay ?? false;
      this.thumbnail = args.video_thumb ?? '';
    })
  }
}

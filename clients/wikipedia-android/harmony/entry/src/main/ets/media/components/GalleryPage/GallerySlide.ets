@ComponentV2
export struct GallerySlide {
  @Require @Param source: ResourceStr
  @Param videoUrl: string = ''
  @Param active: boolean = false
  @Event onLoaded: () => void = () => {}
  @Event onFailed: () => void = () => {}
  @Event toggle: () => void = () => {}
  @Local private zoom: number = 1
  @Local private x: number = 0
  @Local private y: number = 0
  @Local private busy: boolean = true
  @Local private playing: boolean = false
  private video: VideoController = new VideoController()
  private startZoom: number = 1
  private startX: number = 0
  private startY: number = 0
  private widthVp: number = 0
  private heightVp: number = 0

  @Monitor('active')
  pauseHidden(): void {
    if (!this.active && this.playing) {
      this.video.pause()
    }
  }

  private limit(offset: number, size: number): number {
    const range = size * (this.zoom - 1) / 2
    return Math.min(range, Math.max(-range, offset))
  }

  private resize(scale: number): void {
    this.zoom = Math.min(3, Math.max(1, scale))
    this.x = this.limit(this.x, this.widthVp)
    this.y = this.limit(this.y, this.heightVp)
  }

  @Builder
  photo() {
    Image(this.source).width('100%').height('100%').objectFit(ImageFit.Contain)
      .draggable(false).scale({ x: this.zoom, y: this.zoom }).translate({ x: this.x, y: this.y })
      .onComplete(() => {
        this.busy = false
        this.onLoaded()
      })
      .onError(() => this.onFailed())
      .gesture(GestureGroup(GestureMode.Exclusive,
        PinchGesture().onActionStart(() => {
          this.startZoom = this.zoom
        }).onActionUpdate((event: GestureEvent) => this.resize(this.startZoom * event.scale)),
        PanGesture().onActionStart(() => {
          this.startX = this.x
          this.startY = this.y
        }).onActionUpdate((event: GestureEvent) => {
          this.x = this.limit(this.startX + event.offsetX, this.widthVp)
          this.y = this.limit(this.startY + event.offsetY, this.heightVp)
        }),
        TapGesture({ count: 2 }).onAction(() => this.resize(this.zoom < 1.75 ? 1.75 : this.zoom < 3 ? 3 : 1)),
        TapGesture().onAction(() => this.toggle())))
      .onGestureJudgeBegin((info: GestureInfo) => {
        if (info.type === GestureControl.GestureType.PAN_GESTURE && this.zoom < 1.01) {
          return GestureJudgeResult.REJECT
        }
        return GestureJudgeResult.CONTINUE
      })
  }

  build() {
    Stack() {
      if (!this.videoUrl) {
        this.photo()
      } else if (this.playing) {
        Video({ src: this.videoUrl, controller: this.video })
          .width('100%').height('100%').objectFit(ImageFit.Contain).controls(true)
          .onPrepared(() => {
            this.busy = false
            if (this.active) {
              this.video.start()
            }
          })
          .onError(() => {
            this.busy = false
            this.playing = false
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.gallery_error_video_failed') })
          })
      } else {
        Stack() {
          if (this.source) {
            Image(this.source).width('100%').height('100%').objectFit(ImageFit.Contain)
              .onComplete(() => {
                this.busy = false
                this.onLoaded()
              }).onError(() => this.onFailed())
          }
          Image($r('app.media.ic_play_circle')).width(128).height(128)
        }.width('100%').height('100%').onClick(() => {
          this.playing = true
          this.busy = true
        }).onAppear(() => {
          if (!this.source) {
            this.busy = false
            this.onLoaded()
          }
        })
      }
      if (this.busy) {
        LoadingProgress().width(48).height(48).hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height('100%').clip(true)
    .onAreaChange((oldArea: Area, area: Area) => {
      this.widthVp = Number(area.width)
      this.heightVp = Number(area.height)
    })
  }
}

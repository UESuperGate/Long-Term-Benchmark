import { ElementSampleMediaRenderer } from '../SampleMediaRenderer/SampleMediaRenderer'
import { ElementInvalidContentView } from '../InvalidContentView/InvalidContentView'
import { ElementNotFoundContentView } from '../NotFoundContentView/NotFoundContentView'
import { ElementPlaybackSpeedButton } from '../PlaybackSpeedButton/PlaybackSpeedButton'
import { ElementWaveformPlaybackView } from '../WaveformPlaybackView/WaveformPlaybackView'
import { TimelineProtectionState } from './TimelineItemEventContentViewModels'
@ObservedV2
export class MessageContent {
  @Trace kind?: string
  @Trace body?: string
  @Trace uri?: string
  @Trace images?: string[]
  @Trace progress?: number
  @Trace waveform?: number[]
  @Trace choices?: string[]
}
// Implementation: MessagesPage
// features/messages/impl/src/main/kotlin/io/element/android/features/messages/impl/timeline/components/event/TimelineItemEventContentView.kt
@ComponentV2
export struct ElementTimelineItemEventContentView {
  @Param eventId?: string = undefined
  @Param content?: Object = undefined
  @Event onContentClick?: () => void
  @Event onGalleryItemClick?: (arg0: number) => void
  @Param timelineProtectionState?: TimelineProtectionState = undefined
  @Event onLongClick?: () => void
  @Event onLinkClick?: (arg0: Object) => void
  @Event onLinkLongClick?: (arg0: Object) => void
  @Event eventSink?: (arg0: Object) => void
  @Event onContentLayoutChange?: (arg0: Object) => void

  @Local playing: boolean = false
  @Local speed: number = 1
  @Local vote: string = ''
  private item(): MessageContent {
    if (typeof this.content === 'string') { return { body: this.content } }
    return (this.content as MessageContent | undefined) ?? new MessageContent()
  }
  build() {
    Column({ space: 4 }) {
      if (this.item().kind === 'invalid') {
        ElementInvalidContentView()
      } else if (this.item().kind === 'missing') {
        ElementNotFoundContentView()
      } else {
        if (this.item().kind === 'sample') {
          ElementSampleMediaRenderer().height(180)
        } else if (this.item().kind === 'image' || this.item().kind === 'sticker' || this.item().kind === 'location') {
          Image(this.item().uri || $r('app.media.sample_map')).objectFit(ImageFit.Contain).constraintSize({ maxHeight: 280 })
            .borderRadius(10)
        } else if (this.item().kind === 'video') {
          Video({ src: this.item().uri ?? '' }).height(180).controls(true)
        } else if (this.item().kind === 'gallery') {
          Swiper() {
            ForEach(this.item().images ?? [], (url: string, index: number) => {
              Image(url).objectFit(ImageFit.Contain).onClick(() => this.onGalleryItemClick?.(index))
            }, (url: string) => url)
          }.height(180)
        } else if (this.item().kind === 'file' || this.item().kind === 'attachments') {
          Image($r('app.media.ic_compound_document')).width(24).height(24)
        } else if (this.item().kind === 'voice' || this.item().kind === 'audio') {
          Row({ space: 8 }) {
            Image(this.playing ? $r('app.media.ic_compound_pause_solid') : $r('app.media.ic_compound_play_solid')).width(24).height(24)
              .onClick(() => { this.playing = !this.playing; this.eventSink?.(this.playing ? 'play' : 'pause') })
            if (this.item().waveform?.length) {
              ElementWaveformPlaybackView({ waveform: this.item().waveform,
                playbackProgress: this.item().progress ?? 0, isPlaying: this.playing,
                onSeek: (progress: number) => this.eventSink?.(progress) }).layoutWeight(1)
            } else {
              Progress({ value: this.item().progress ?? 0 }).layoutWeight(1)
            }
            ElementPlaybackSpeedButton({ speed: this.speed, uiOnClick: () => {
              this.speed = this.speed === 2 ? 1 : this.speed + 0.5
              this.eventSink?.(this.speed)
            } })
          }.width('100%')
        }
        if (this.item().kind === 'link') {
          Text(this.item().body).fontColor($r('app.color.compound_text_link_external')).decoration({ type: TextDecorationType.Underline })
            .gesture(GestureGroup(GestureMode.Exclusive,
              LongPressGesture().onAction(() => this.onLinkLongClick?.(this.item().body ?? '')),
              TapGesture().onAction(() => this.onLinkClick?.(this.item().body ?? ''))))
        } else if (this.item().body) {
          Text(this.item().body).fontSize(16).fontColor($r('app.color.compound_text_primary'))
            .fontStyle(this.item().kind === 'redacted' ? FontStyle.Italic : FontStyle.Normal)
        }
        if (this.item().kind === 'poll') {
          ForEach(this.item().choices ?? [], (option: string) => {
            Text(option).padding(8).width('100%').borderRadius(8)
              .backgroundColor(this.vote === option ? $r('app.color.compound_bg_accent_subtle') : $r('app.color.compound_bg_canvas_default'))
              .onClick(() => { this.vote = option; this.eventSink?.(option) })
          }, (option: string) => option)
          Row({ space: 16 }) {
            Image($r('app.media.ic_compound_edit')).width(24).height(24).onClick(() => this.eventSink?.('editPoll'))
            Image($r('app.media.ic_compound_polls_end')).width(24).height(24).onClick(() => this.eventSink?.('endPoll'))
          }
        }
      }
    }.alignItems(HorizontalAlign.Start).onAreaChange((_, area) => this.onContentLayoutChange?.(area))
      .gesture(GestureGroup(GestureMode.Exclusive, LongPressGesture().onAction(() => this.onLongClick?.()),
        TapGesture().onAction(() => this.onContentClick?.())))
  }
}

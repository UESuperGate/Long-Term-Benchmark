import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { OnThisDayGameEvent } from '../../model/OnThisDayGamePlayPage/OnThisDayGameQuestion'

@ComponentV2
export struct GameQuestionCard {
  @Param event: OnThisDayGameEvent = { year: 1983, text: '',
    thumbnailUrl: 'https://upload.wikimedia.org/wikipedia/commons/thumb/1/1a/Flag_of_Argentina.svg/320px-Flag_of_Argentina.svg.png' }
  @Param selected: boolean = false
  @Param revealed: boolean = false
  @Param status: string = 'pending'
  @Param motion: string = 'settled'
  @Param ordinal: number = 1
  @Event onChoose: () => void = () => {}

  private dateColor(): ResourceColor {
    if (this.status === 'correct') {
      return $r('app.color.green600')
    }
    if (this.status === 'incorrect') {
      return $r('app.color.red700')
    }
    return wikiTheme.background
  }

  build() {
    Column() {
      // SHEET-NO-DRAG: This is a selectable game card, not a sheet (fragment_on_this_day_game_play.xml:35).
      Stack({ alignContent: Alignment.BottomEnd }) {
        Scroll() {
          Row() {
            Text(this.event.text).fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
              .layoutWeight(1).padding({ left: 16, bottom: 16 })
            if (this.event.thumbnailUrl.length > 0) {
              Image(this.event.thumbnailUrl).width(110).height(110).objectFit(ImageFit.Cover)
                .borderRadius(4).margin({ left: 16, right: 10 })
            }
          }.width('100%').alignItems(VerticalAlign.Top).padding({ top: 16, right: 6 })
        }.width('100%').height('100%').align(Alignment.TopStart).scrollBar(BarState.On)
          .onClick(() => this.onChoose())
        if (this.revealed && this.status !== 'pending') {
          Image(this.status === 'correct' ? $r('app.media.check_circle_24px') :
            $r('app.media.ic_cancel_24px')).supportSvg2(true)
            .colorFilter(tintFilter(this.dateColor())).width(32).height(32)
            .align(Alignment.BottomEnd).margin({ right: 16, bottom: 16 })
            .hitTestBehavior(HitTestMode.None)
        }
      }.width('100%').layoutWeight(1)
        .backgroundColor(wikiTheme.paper)
        .border({ width: this.selected && !this.revealed ? 2 : 1,
          color: this.selected && !this.revealed ? wikiTheme.progressive : wikiTheme.border, radius: 2 })
        .shadow({ radius: 4, color: $r('app.color.gray400'), offsetY: 2 })
        .onClick(() => this.onChoose())
      if (this.revealed) {
        Text(String(this.event.year)).fontSize(14)
          .fontColor(this.status === 'pending' ? wikiTheme.primary : Color.White)
          .padding({ left: 8, right: 8, top: 2, bottom: 3 })
          .backgroundColor(this.dateColor()).borderRadius(12)
          .margin({ top: -12 }).hitTestBehavior(HitTestMode.None)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
      .opacity(this.motion === 'settled' ? 1 : 0)
      .translate({ x: this.motion === 'entering' ? 400 : this.motion === 'leaving' ? -400 : 0 })
      .animation({ duration: this.motion === 'leaving' ? 250 : 750,
        delay: this.motion === 'leaving' ? (this.ordinal - 1) * 250 : 500 + this.ordinal * 750,
        curve: this.motion === 'leaving' ? Curve.EaseIn : Curve.EaseOut })
  }
}

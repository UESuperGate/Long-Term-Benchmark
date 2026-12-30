import { RoutePayload } from '../launch/RoutePayload'
import media from '@ohos.multimedia.media'
import audio from '@ohos.multimedia.audio'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { GameQuestionCard } from './components/OnThisDayGamePlayPage/GameQuestionCard'
import { OnThisDayGameToolbar } from './components/OnThisDayGamePage/OnThisDayGameToolbar'
import { finishOnThisDayGame } from './OnThisDayGamePage'
import { onThisDayGameChrome } from './viewmodel/OnThisDayGamePageViewModel'
import { OnThisDayGamePlayArgs, OnThisDayGamePlayPageViewModel } from './viewmodel/OnThisDayGamePlayPageViewModel'

@Builder
export function OnThisDayGamePlayPageBuilder() {
  OnThisDayGamePlayPage()
}

@ComponentV2
export struct OnThisDayGamePlayPage {
  @Local private vm: OnThisDayGamePlayPageViewModel = new OnThisDayGamePlayPageViewModel()
  @Local private motion: string = 'entering'
  private pathStack: NavPathStack = new NavPathStack()
  private args: OnThisDayGamePlayArgs = {}
  private scoreSlots: number[] = [0, 1, 2, 3, 4]
  private soundPool?: media.SoundPool

  private async playSound(name: string): Promise<void> {
    if (!onThisDayGameChrome.soundOn) {
      return
    }
    try {
      if (!this.soundPool) {
        const renderer: audio.AudioRendererInfo = {
          usage: audio.StreamUsage.STREAM_USAGE_MUSIC, rendererFlags: 1
        }
        this.soundPool = await media.createSoundPool(3, renderer)
        this.soundPool.on('loadComplete', (soundId: number) => {
          this.soundPool?.play(soundId).catch(() => {})
        })
      }
      const context = this.getUIContext().getHostContext()
      const file = await context!.resourceManager.getRawFd(name + '.ogg')
      await this.soundPool.load(file.fd, file.offset, file.length)
    } catch (_) {
      // Missing or unavailable audio must not interrupt the question flow.
    }
  }

  aboutToDisappear(): void {
    const pool = this.soundPool
    // Allow the completion cue to finish after the result page covers play.
    setTimeout(() => { pool?.release().catch(() => {}) }, 2000)
    this.soundPool = undefined
  }

  private close(): void {
    finishOnThisDayGame(this.pathStack)
  }

  private retry(): void {
    this.vm.retry(this.args.date)
    onThisDayGameChrome.showDate = this.vm.phase === 'question'
    onThisDayGameChrome.dateText = this.vm.dateText
    this.startEntrance()
  }

  private startEntrance(): void {
    this.motion = 'entering'
    setTimeout(() => { this.motion = 'settled' }, 16)
  }

  private advance(): void {
    if (this.motion !== 'settled') {
      return
    }
    if (this.vm.phase === 'revealed' && this.vm.index < this.vm.questions.length - 1) {
      this.motion = 'leaving'
      setTimeout(() => {
        this.vm.submitOrAdvance()
        this.startEntrance()
      }, 500)
      return
    }
    const transition = this.vm.submitOrAdvance()
    if (transition === 'correct') {
      void this.playSound('sound_completion')
    } else if (transition === 'incorrect') {
      void this.playSound('sound_error')
    }
    if (transition === 'ended') {
      onThisDayGameChrome.gameEnded = true
      onThisDayGameChrome.showDate = false
      // Android adds the result fragment above play and marks the game completed.
      this.pathStack.pushPathByName('OnThisDayGameResultPage', {
        invokeSource: this.args.invokeSource ?? '',
        date: this.args.date,
        wikiSite: this.args.wikiSite,
        gameStatus: 1,
        gameCompleted: true,
        score: this.vm.answers.filter((value: boolean) => value).length,
        totalQuestions: this.vm.questions.length
      } as RoutePayload)
      void this.playSound('sound_logo')
    }
  }

  @Builder
  private score() {
    Row() {
      ForEach(this.scoreSlots, (slot: number) => {
        if (this.vm.scoreStatus(slot) === 'pending') {
          Row().width(22).height(22)
            .border({ width: 2, color: wikiTheme.paper, radius: 11 }).margin({ right: 2 })
        } else {
          Image(this.vm.scoreStatus(slot) === 'correct' ? $r('app.media.check_circle_24px') :
            $r('app.media.ic_cancel_24px')).width(22).height(22).supportSvg2(true)
            .colorFilter(tintFilter(this.vm.scoreStatus(slot) === 'correct' ?
              $r('app.color.green600') : $r('app.color.red700'))).margin({ right: 2 })
        }
      }, (slot: number) => `${slot}-${this.vm.scoreStatus(slot)}`)
    }
  }

  @Builder
  private bottomBar() {
    Row() {
      this.score()
      Blank()
      if (this.vm.selectedCard !== 0 || this.vm.phase === 'revealed') {
        Row() {
          Text(this.vm.phase === 'revealed' ?
            (this.vm.index >= this.vm.questions.length - 1 ? $r('app.string.on_this_day_game_finish') :
              $r('app.string.on_this_day_game_next')) : $r('app.string.on_this_day_game_submit'))
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor(wikiTheme.paper)
          Image($r('app.media.ic_arrow_forward_black_24dp')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.paper)).margin({ left: 8 })
        }.padding({ left: 8 }).onClick(() => this.advance())
      }
    }.width('100%').height(62).padding({ left: 16, right: 16 })
      .backgroundColor(wikiTheme.progressive)
  }

  @Builder
  private question() {
    Column() {
      if (this.vm.phase === 'question') {
        Text($r('app.string.on_this_day_game_title')).fontSize(24).fontFamily('serif')
          .fontColor(wikiTheme.primary).margin({ top: 32, bottom: 32 })
          .opacity(this.motion === 'entering' ? 0 : 1)
          .animation({ duration: 750, delay: 500, curve: Curve.EaseOut })
      } else {
        Blank().height(32)
      }
      GameQuestionCard({
        event: this.vm.currentQuestion().first,
        selected: this.vm.selectedCard === 1,
        revealed: this.vm.phase === 'revealed',
        status: this.vm.status(1),
        motion: this.motion,
        ordinal: 1,
        onChoose: () => { if (this.motion === 'settled') { this.vm.choose(1) } }
      }).layoutWeight(1)
      Row() {
        if (this.vm.phase === 'revealed') {
          Text(this.vm.correct ? $r('app.string.on_this_day_game_correct') :
            $r('app.string.on_this_day_game_incorrect'))
            .fontSize(16).fontColor(wikiTheme.primary)
          if (this.vm.correct) {
            Text($r('app.string.on_this_day_game_point')).fontSize(16)
              .fontColor($r('app.color.green600')).margin({ left: 8 })
          }
        }
      }.width('100%').height(80).justifyContent(FlexAlign.Center)
      GameQuestionCard({
        event: this.vm.currentQuestion().second,
        selected: this.vm.selectedCard === 2,
        revealed: this.vm.phase === 'revealed',
        status: this.vm.status(2),
        motion: this.motion,
        ordinal: 2,
        onChoose: () => { if (this.motion === 'settled') { this.vm.choose(2) } }
      }).layoutWeight(1).margin({ bottom: 32 })
      this.bottomBar()
    }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        OnThisDayGameToolbar({
          showDate: onThisDayGameChrome.showDate,
          dateText: onThisDayGameChrome.dateText,
          gameEnded: onThisDayGameChrome.gameEnded,
          onClose: () => this.close()
        })
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.phase === 'loading') {
            LoadingProgress().width(48).height(48).align(Alignment.Center)
          } else if (this.vm.phase === 'error') {
            WikiErrorView({
              caught: this.vm.errorMessage,
              errorType: 'generic',
              retryForGenericError: true,
              retryClickListener: () => this.retry(),
              backClickListener: () => this.close()
            }).align(Alignment.Center)
          } else {
            this.question()
          }
        }.width('100%').layoutWeight(1).backgroundColor(wikiTheme.paper)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.args = (ctx.pathInfo.param as OnThisDayGamePlayArgs | undefined) ?? {}
      this.vm.initialize(this.args.date)
      onThisDayGameChrome.gameEnded = false
      onThisDayGameChrome.showDate = this.vm.phase === 'question'
      onThisDayGameChrome.dateText = this.vm.dateText
      this.startEntrance()
    })
  }
}

import { RoutePayload } from '../launch/RoutePayload'
import { curves } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'
import { sensor, vibrator } from '@kit.SensorServiceKit'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { FadeInAsyncImage } from '../configuration/components/FadeInAsyncImage/FadeInAsyncImage'
import { WikiTheme } from '../configuration/WikiTheme'
import { withAlphaOf } from '../configuration/ThemeColor'
import { tintFilter } from '../configuration/IconTint'
import { RandomArticle, RandomArgs } from './model/RandomPage/RandomArticle'
import { RandomPageViewModel } from './viewmodel/RandomPageViewModel'
import { SaveArticleSheetDialog } from '../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { showDarkSystemBars, restoreSystemBars, SystemBarSnapshot } from '../configuration/SystemBars'

@Builder
export function RandomPageBuilder() {
  RandomPage()
}

@ComponentV2
export struct RandomPage {
  private theme: WikiTheme = new WikiTheme()
  private vm: RandomPageViewModel = new RandomPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()
  private pager: SwiperController = new SwiperController()
  private previousBars?: SystemBarSnapshot
  private barsVisible: boolean = false
  @Local rotation: number = 0
  @Local saveTarget?: RandomArticle
  @Local showSave: boolean = false

  aboutToAppear(): void {
    this.theme.select(2)
  }

  private onMotion = (data: sensor.AccelerometerResponse): void => {
    if (!this.showSave && this.vm.shake(data.x, data.y, data.z)) {
      this.pager.showNext()
      try {
        vibrator.startVibration({ type: 'time', duration: 80 }, { usage: 'touch' })
          .catch(() => console.warn('RandomPage vibration unavailable'))
      } catch {
        console.warn('RandomPage vibration unsupported')
      }
    }
  }

  private listen(active: boolean): void {
    try {
      if (active) {
        this.vm.resume()
        sensor.on(sensor.SensorId.ACCELEROMETER, this.onMotion, { interval: 'ui' })
      } else {
        sensor.off(sensor.SensorId.ACCELEROMETER, this.onMotion)
      }
    } catch {
      console.warn('RandomPage motion sensor unavailable')
    }
  }

  private open(item: RandomArticle): void {
    const history: RoutePayload = { title: item, source: 7 }
    const args: RoutePayload = {
      title: item.text, displayText: item.displayText, description: item.description,
      extract: item.extract, thumbnail: item.thumbUrl, wikiSite: item.wikiSite,
      action: 'org.wikipedia.load_in_new_tab', inNewTab: true, historyEntry: history
    }
    this.pathStack.pushPathByName('PagePage', args)
  }

  @Builder
  header() {
    Column() {
      Row({ space: 8 }) {
        Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter($r('app.color.white'))).matchTextDirection(true)
          .accessibilityText($r('app.string.search_back_button_content_description')).accessibilityDescription($r('app.string.search_back_button_content_description'))
          .onClick(() => this.pathStack.pop())
        Text($r('app.string.view_random_card_title')).fontSize(24).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.white')).layoutWeight(1).hitTestBehavior(HitTestMode.None)
      }.width('100%').height(56).padding({ left: 4, right: 4 })
      .background(withAlphaOf($r('app.color.black'), 0.8), { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
      .hitTestBehavior(HitTestMode.Transparent)
      Row().width('100%').height(80).hitTestBehavior(HitTestMode.None)
        .linearGradient({ direction: GradientDirection.Bottom, colors: [
          [withAlphaOf($r('app.color.black'), 0.8), 0], [withAlphaOf($r('app.color.black'), 0.7), 0.18],
          [withAlphaOf($r('app.color.black'), 0.5), 0.38], [withAlphaOf($r('app.color.black'), 0.3), 0.58],
          [withAlphaOf($r('app.color.black'), 0.15), 0.76], [withAlphaOf($r('app.color.black'), 0.05), 0.9],
          [Color.Transparent, 1]
        ] })
    }.width('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  article(index: number) {
    Stack({ alignContent: Alignment.BottomStart }) {
      if (this.vm.articles[index].thumbUrl) {
        FadeInAsyncImage({ model: this.vm.articles[index].thumbUrl.replace(/\/\d+px-/, '/960px-'), contentScale: ImageFit.Cover })
          .width('100%').height('100%').backgroundColor($r('app.color.black'))
      }
      Column() {
        Row().width('100%').height(120)
          .linearGradient({ direction: GradientDirection.Bottom, colors: [
            [Color.Transparent, 0], [withAlphaOf($r('app.color.black'), 0.05), 0.18],
            [withAlphaOf($r('app.color.black'), 0.15), 0.38], [withAlphaOf($r('app.color.black'), 0.3), 0.58],
            [withAlphaOf($r('app.color.black'), 0.5), 0.76], [withAlphaOf($r('app.color.black'), 0.7), 0.9],
            [withAlphaOf($r('app.color.black'), 0.8), 1]
          ] })
        Column() {
          HtmlText({ text: this.vm.articles[index].displayText, color: $r('app.color.white'), style: { size: 24, family: 'serif' },
            lineHeight: 32, maxLines: 3 })
          if (this.vm.articles[index].description) {
            HtmlText({ text: this.vm.articles[index].description, color: withAlphaOf($r('app.color.white'), 0.8), lineHeight: 20, maxLines: 2 })
              .margin({ top: 4 })
          }
          Divider().width(48).strokeWidth(1).color(withAlphaOf($r('app.color.white'), 0.8)).margin({ top: 12, bottom: 12 })
          if (this.vm.articles[index].extract) {
            HtmlText({ text: this.vm.articles[index].extract, color: $r('app.color.white'), lineHeight: 20, maxLines: 8 })
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, bottom: 24 })
        .backgroundColor(withAlphaOf($r('app.color.black'), 0.8))
      }.width('100%').direction(/^(ar|fa|ur|he|yi|ps|sd|ckb)([.-]|$)/.test(this.vm.articles[index].wikiSite) ? Direction.Rtl : Direction.Ltr)
    }.width('100%').height('100%').onClick(() => this.open(this.vm.articles[index]))
  }

  @Builder
  errorButton(label: Resource, action: () => void) {
    Text(label).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.theme.progressive)
      .lineHeight(24).padding({ left: 16, right: 16, top: 8, bottom: 8 }).borderRadius(4).onClick(action)
  }

  @Builder
  controls() {
    Row({ space: 32 }) {
      Image($r('app.media.ic_replay_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(this.theme.progressive))
        .enabled(this.vm.current > 0).opacity(this.vm.current > 0 ? 1 : 0.5)
        .onClick(() => this.pager.showPrevious())
      Stack() {
        Image($r('app.media.ic_dice_24')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(this.theme.paper)).rotate({ angle: this.rotation })
      }.width(48).height(48).borderRadius(12).backgroundColor(this.theme.progressive)
      .accessibilityText($r('app.string.view_next_random_article')).accessibilityDescription($r('app.string.view_next_random_article'))
      .onClick(() => {
        this.getUIContext().animateTo({ curve: curves.springMotion() }, () => { this.rotation += 360 })
        this.pager.showNext()
      })
      Image(this.vm.saved ? $r('app.media.ic_bookmark_white_24dp') : $r('app.media.ic_bookmark_border_white_24dp'))
        .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(this.theme.progressive))
        .accessibilityText($r('app.string.button_add_to_reading_list')).accessibilityDescription($r('app.string.button_add_to_reading_list'))
        .enabled(this.vm.current < this.vm.articles.length).opacity(this.vm.current < this.vm.articles.length ? 1 : 0.5)
        .onClick(() => {
          this.saveTarget = this.vm.articles[this.vm.current]
          // OVERLAY: SaveArticleSheetDialog
          this.showSave = this.saveTarget !== undefined
        })
    }.width('100%').justifyContent(FlexAlign.Center).padding({ top: 16, bottom: 16 })
    .background(this.theme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.BOTTOM] })
  }

  @Builder
  illustration() {
    Image($r('app.media.shake_to_shuffle')).width('100%').height(188).objectFit(ImageFit.Contain)
  }

  @Builder
  private saveSheet() {
    if (this.saveTarget) {
      SaveArticleSheetDialog({
        article: { title: this.saveTarget.text, description: this.saveTarget.description,
          thumbUrl: this.saveTarget.thumbUrl, isSaved: this.vm.saved },
        onToggleSaved: (removeEverywhere: boolean) => {
          if (this.saveTarget) this.vm.updateSaved(this.saveTarget, !this.vm.saved)
          this.showSave = false
        },
        onDismiss: () => { this.showSave = false }
      })
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Swiper(this.pager) {
            ForEach(this.vm.slots, (index: number) => {
              Stack() {
                if (index < this.vm.articles.length) {
                  this.article(index)
                } else if (this.vm.error !== undefined) {
                  Column() {
                    Text(this.vm.error).fontSize(16).lineHeight(24).fontColor(this.theme.primary)
                    Row() {
                      this.errorButton($r('app.string.error_back'), () => { this.pathStack.pop() })
                      this.errorButton($r('app.string.page_error_retry'), () => this.vm.load())
                    }.margin({ top: 16 })
                  }.padding(32)
                } else {
                  LoadingProgress().width(40).height(40).color(this.theme.progressive)
                }
              }.width('100%').height('100%').backgroundColor(this.theme.background)
            }, (index: number) => index.toString())
          }.width('100%').layoutWeight(1).loop(false).indicator(false).cachedCount(1)
          .onChange((index: number) => this.vm.select(index))
          this.controls()
        }.width('100%').height('100%')
        this.header()
        if (this.vm.showPrompt) {
          Stack() {
            Row().width('100%').height('100%').backgroundColor(withAlphaOf($r('app.color.black'), 0.32))
              .onClick(() => this.vm.dismiss())
            Column() {
              WikipediaAlertDialog({
                theme: this.theme,
                title: $r('app.string.randomizer_shake_prompt_title'),
                message: $r('app.string.randomizer_shake_prompt_message'),
                image: this.illustration,
                confirmButtonText: $r('app.string.onboarding_got_it'),
                confirmButtonColor: this.theme.progressive,
                onConfirmButtonClick: () => this.vm.dismiss(),
                onDismissRequest: () => this.vm.dismiss()
              })
            }.width('100%').constraintSize({ maxWidth: 624 }).padding({ left: 32, right: 32 })
          }.width('100%').height('100%')
        }
      }.width('100%').height('100%')
      .bindSheet(this.showSave, this.saveSheet(), {
        showClose: false,
        backgroundColor: this.theme.paper,
        onDisappear: () => { this.showSave = false }
      })
    }.hideTitleBar(true).backgroundColor(this.theme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.start(ctx.pathInfo.param as RandomArgs,
        this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
    .onShown(() => {
      this.listen(true)
      this.barsVisible = true
      void showDarkSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext)
        .then((previous: SystemBarSnapshot | undefined) => {
          this.previousBars = previous
          if (!this.barsVisible) void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, previous)
        })
    })
    .onHidden(() => {
      this.listen(false)
      this.barsVisible = false
      void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, this.previousBars)
    })
    .onBackPressed(() => {
      if (!this.vm.showPrompt) {
        return false
      }
      this.vm.dismiss()
      return true
    })
  }
}

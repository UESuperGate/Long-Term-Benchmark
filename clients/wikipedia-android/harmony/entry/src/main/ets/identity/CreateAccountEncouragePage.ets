import { LengthMetrics } from '@kit.ArkUI'
import { AppButton } from '../configuration/components/AppButton/AppButton'
import { AppTextButton } from '../configuration/components/AppTextButton/AppTextButton'
import { PageIndicator } from '../configuration/components/PageIndicator/PageIndicator'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { tintFilter } from '../configuration/IconTint'
import { wikiTheme } from '../configuration/WikiTheme'
import { CreateAccountEncouragePageViewModel } from './viewmodel/CreateAccountEncouragePageViewModel'
import { CollectionStore } from '../collection/model/CollectionStore'
import { common } from '@kit.AbilityKit'

@Builder
export function CreateAccountEncouragePageBuilder() {
  CreateAccountEncouragePage()
}

@ComponentV2
export struct CreateAccountEncouragePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: CreateAccountEncouragePageViewModel = new CreateAccountEncouragePageViewModel()
  @Local private page: number = 0

  @Builder
  card(background: Resource, illustration: Resource, title: () => Resource, description: Resource) {
    WikiCard({ elevation: 0, shape: 28, containerColor: background, contentColor: background }) {
      Scroll() {
        Column() {
          Image(illustration).width(200).height(200).objectFit(ImageFit.Contain)
          Text(title()).width('100%').fontSize(16).lineHeight(24).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.gray700')).margin({ top: 16 })
          Text(description).width('100%').fontSize(14).lineHeight(20)
            .fontColor($r('app.color.gray700')).margin({ top: 4 })
        }.width('100%').padding({ left: 16, right: 16, top: 32, bottom: 32 })
      }.width('100%').height('100%').align(Alignment.Center).scrollBar(BarState.Off)
    }
  }

  @Builder
  footer() {
    Column() {
      PageIndicator({ pageCount: 4, currentPage: this.page }).margin({ top: 8, bottom: 32 })
      AppButton({ action: () => this.vm.createAccount(this.pathStack) }) {
        Text($r('app.string.create_account_button')).width('100%').textAlign(TextAlign.Center)
          .fontSize(14).fontWeight(FontWeight.Medium).lineHeight(20).fontColor(wikiTheme.paper)
      }
      AppTextButton({ action: () => { this.pathStack.pop() } }) {
        Text($r('app.string.onboarding_maybe_later')).width('100%').textAlign(TextAlign.Center)
          .fontSize(14).fontWeight(FontWeight.Medium).lineHeight(20).fontColor(wikiTheme.progressive)
      }
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  build() {
    NavDestination() {
      Column() {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.ic_close_black_24dp')).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.primary)).width(24).height(24)
        }.width(48).height(48).padding(0).backgroundColor(Color.Transparent)
        .margin({ start: LengthMetrics.vp(8) }).accessibilityText($r('app.string.dialog_close_description'))
        .accessibilityDescription($r('app.string.dialog_close_description'))
        .onClick(() => this.vm.close(this.pathStack))
        Text($r('app.string.create_account_encourage_title'))
          .fontSize(28).lineHeight(36).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
          .padding({ left: 16, right: 16, top: 8, bottom: 24 })
        Row() {
          Swiper() {
            this.card($r('app.color.yellow200'), $r('app.media.yir_puzzle_clock'), () => this.vm.yearTitle(),
              $r('app.string.create_account_encourage_year_in_review_description'))
            this.card($r('app.color.encourage_green200'), $r('app.media.yir_puzzle_cloud'), () => this.vm.savedTitle(),
              $r('app.string.create_account_encourage_saved_articles_description'))
            this.card($r('app.color.encourage_blue200'), $r('app.media.ic_yir_puzzle'), () => this.vm.activityTitle(),
              $r('app.string.create_account_encourage_activity_description'))
            this.card($r('app.color.encourage_lime200'), $r('app.media.yir_puzzle_worker'),
              () => $r('app.string.create_account_encourage_edits_title'),
              $r('app.string.create_account_encourage_edits_description'))
          }.width('100%').height('100%').loop(false).indicator(false).clip(false)
          .prevMargin(8, true).nextMargin(8, true).itemSpace(8)
          .onChange((index: number) => { this.page = index })
        }.width('100%').layoutWeight(1).padding({ left: 16, right: 16 }).clip(true)
        this.footer()
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.vm.recordImpression()
    })
  }
}

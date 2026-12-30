import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { CollectionStore } from './model/CollectionStore'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiCard } from '../configuration/components/WikiCard/WikiCard'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { RecommendedSource, RecommendedSourceArgs } from './model/RecommendedReadingListOnboardingPage/SourceSelectionState'
import { RecommendedReadingListOnboardingPageViewModel } from './viewmodel/RecommendedReadingListOnboardingPageViewModel'

@Builder
export function RecommendedReadingListOnboardingPageBuilder() {
  RecommendedReadingListOnboardingPage()
}

@ComponentV2
export struct RecommendedReadingListOnboardingPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: RecommendedReadingListOnboardingPageViewModel = new RecommendedReadingListOnboardingPageViewModel()

  private close(): void {
    if (this.vm.fromSettings) {
      this.vm.save()
      this.pathStack.pop(true)
    } else {
      this.pathStack.pop()
    }
  }

  private choose(source: RecommendedSource): void {
    this.vm.choose(source)
  }

  private adjust(): void {
    const source = this.vm.confirmAdjust()
    if (source === 'INTERESTS') {
      this.pathStack.pushPathByName('RecommendedReadingListInterestsPage', { fromSettings: true } as RoutePayload)
    }
  }

  private next(): void {
    const source = this.vm.save()
    if (source === 'INTERESTS') {
      this.pathStack.pushPathByName('RecommendedReadingListInterestsPage', { fromSettings: false } as RoutePayload)
    } else {
      // TODO(data-layer) Persist Prefs.isRecommendedReadingListEnabled before opening the list.
      this.pathStack.replacePathByName('ReadingListPage', { readingListMode: 'RECOMMENDED', recommendedEnabled: true })
    }
  }

  @Builder
  private sourceCard(source: RecommendedSource, icon: Resource, title: Resource) {
    WikiCard({ hasBorder: true, elevation: 0, containerColor: this.vm.selected === source ?
      (wikiTheme.mode === 1 || wikiTheme.mode === 2 ? $r('app.color.blue600_30') : $r('app.color.blue300_15')) :
      wikiTheme.paper, action: () => this.choose(source) }) {
      Row() {
        Image(icon).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        Text(title).fontSize(16).fontColor(wikiTheme.primary)
          .fontWeight(this.vm.selected === source ? FontWeight.Bold : FontWeight.Normal)
          .margin({ left: 16, right: 16 })
      }.width('100%').padding(16).alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image(this.vm.fromSettings ? $r('app.media.ic_arrow_back_black_24dp') : $r('app.media.ic_close_black_24dp'))
        .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => this.close())
      if (this.vm.fromSettings) {
        Text($r('app.string.recommended_reading_list_settings_updates_base_title'))
          .fontSize(24).lineHeight(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
          .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private content() {
    Column() {
      if (!this.vm.fromSettings) {
        Blank().layoutWeight(1)
        Text($r('app.string.recommended_reading_list_interest_source_message'))
          .fontSize(22).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
          .width('100%').padding({ left: 16, right: 16 })
          .margin({ bottom: 24 })
      } else {
        Blank().height(16)
      }
      Column({ space: 24 }) {
        this.sourceCard('INTERESTS', $r('app.media.outline_interests_24'),
          $r('app.string.recommended_reading_list_interest_source_interests'))
        if (this.vm.savedEnabled) {
          this.sourceCard('READING_LIST', $r('app.media.ic_bookmark_border_white_24dp'),
            $r('app.string.recommended_reading_list_interest_source_saved'))
        }
        if (this.vm.historyEnabled) {
          this.sourceCard('HISTORY', $r('app.media.ic_history_24'),
            $r('app.string.recommended_reading_list_interest_source_history'))
        }
      }.width('100%').padding({ left: 16, right: 16 })
      if (!this.vm.fromSettings) {
        Blank().layoutWeight(1)
        Column() {
          Divider().color(wikiTheme.border)
          Row() {
            Blank().layoutWeight(1)
            Image($r('app.media.ic_arrow_forward_black_24dp'))
              .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
              .onClick(() => this.next())
          }.width('100%').height(55)
        }.width('100%').height(56)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
  }

  @Builder
  private confirmDialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
        .hitTestBehavior(HitTestMode.Block)
      WikipediaAlertDialog({
        title: $r('app.string.recommended_reading_list_settings_updates_base_dialog_title'),
        message: $r('app.string.recommended_reading_list_settings_updates_base_dialog_message'),
        confirmButtonText: $r('app.string.recommended_reading_list_settings_updates_base_dialog_positive_button'),
        dismissButtonText: $r('app.string.recommended_reading_list_settings_updates_base_dialog_negative_button'),
        onConfirmButtonClick: () => this.adjust(),
        onDismissButtonClick: () => { this.vm.confirmVisible = false },
        onDismissRequest: () => { this.vm.confirmVisible = false }
      })
    }.width('100%').height('100%').alignContent(Alignment.Center)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.renderToolbar()
          if (this.vm.status === 'loading') {
            Progress({ value: 0, type: ProgressType.Linear }).width('100%')
              .color(wikiTheme.progressive).backgroundColor(wikiTheme.border)
          } else if (this.vm.status === 'error') {
            Column() {
              WikiErrorView({ backClickListener: () => this.close(), retryClickListener: () => this.vm.retry() })
                .width('100%').height('100%')
            }.width('100%').layoutWeight(1)
          } else {
            Column() {
              this.content()
            }.width('100%').layoutWeight(1)
          }
        }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
        if (this.vm.confirmVisible) {
          this.confirmDialog()
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
        const args: RecommendedSourceArgs = (ctx.pathInfo.param as RecommendedSourceArgs) ?? {}
        this.vm.init(args)
        if (args.startFromSourceSelection === false) {
          this.pathStack.replacePathByName('RecommendedReadingListInterestsPage', { fromSettings: this.vm.fromSettings })
        }
      })
      .onBackPressed(() => { this.close(); return true })
  }
}

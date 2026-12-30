import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { InfoActionScreen } from '../../../configuration/components/InfoActionScreen/InfoActionScreen'
import { SemanticSearchResultCard } from '../../../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreen'
import { WikiSearchResult } from '../../../configuration/components/SemanticSearchResultsScreen/SemanticSearchResultsScreenModels'
import { AppButton } from '../../../configuration/components/AppButton/AppButton'

@ComponentV2
export struct SearchInfo {
  @Param language: string = 'en'
  @Event close: () => void = () => {}

  private sample(key: string): string {
    const code = ['ja', 'fr', 'ar'].includes(this.language) ? this.language : 'en'
    return this.getUIContext().getHostContext()!.resourceManager.getStringByNameSync('semantic_search_info_dialog_' + key + '_' + code)
  }

  private item(): WikiSearchResult {
    return { type: 'SEMANTIC', pageTitle: { wikiSite: this.language, text: this.sample('article_title'),
      thumbUrl: this.sample('article_thumbnail_url') }, sectionTitle: this.sample('article_section_title'),
      snippet: this.sample('sample_snippet'), editCounts: 2348, referenceCounts: 35, lastUpdated: '2026-10-05T12:00:00Z' }
  }

  private learnMore(): void {
    const host = this.getUIContext().getHostContext() as common.UIAbilityContext
    host.startAbility({ action: 'ohos.want.action.viewData', uri: host.resourceManager.getStringSync($r('app.string.semantic_search_info_learn_more_link').id) })
      .catch(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_unknown') }))
    this.close()
  }

  @LocalBuilder
  example() {
    Column({ space: 16 }) {
      Row({ space: 8 }) {
        Image($r('app.media.outline_search_24')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        Text(this.sample('search_string')).fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary).layoutWeight(1)
      }.width('100%')
      SemanticSearchResultCard({ item: this.item(), languageCode: this.language, preview: true })
      AppButton({ buttonBackground: wikiTheme.background, action: () => this.learnMore() }) {
        Row({ space: 8 }) {
          Text($r('app.string.on_this_day_game_menu_info')).fontSize(16).fontColor(wikiTheme.progressive)
          Image($r('app.media.ic_open_in_new_black_24px')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        }.width('100%').justifyContent(FlexAlign.Center)
      }
    }.width('100%').padding({ top: 24 })
  }

  build() {
    InfoActionScreen({ title: $r('app.string.semantic_search_info_dialog_title'), message: $r('app.string.semantic_search_info_dialog_message'),
      onCloseClick: this.close, bottomContent: this.example })
      .direction(this.language === 'ar' ? Direction.Rtl : Direction.Ltr)
  }
}

import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'
import { WikiCard } from '../WikiCard/WikiCard'
import { WikiErrorView } from '../WikiErrorView/WikiErrorView'
import { WikiGameState, WikiErrorClickEvents } from './WikiGamesModuleModels'

@ComponentV2
export struct WikiGamesModule {
  @Require @Param uiState: WikiGameState
  @Event onPlayGameCardClick?: () => void
  @Event onStatsCardClick?: () => void
  @Param wikiErrorClickEvents: WikiErrorClickEvents | undefined = undefined

  build() {
    if (this.uiState.status === 'loading') {
      // Android ActivityTabShimmerView occupies 160dp while statistics load.
      Column() {}.width('100%').height(160).backgroundColor(wikiTheme.background).borderRadius(12)
    } else if (this.uiState.status === 'error') {
      WikiErrorView({ caught: this.uiState.error, retryForGenericError: true,
        retryClickListener: this.wikiErrorClickEvents?.retryClickListener,
        backClickListener: this.wikiErrorClickEvents?.backClickListener,
        nextClickListener: this.wikiErrorClickEvents?.nextClickListener,
        loginClickListener: this.wikiErrorClickEvents?.loginClickListener })
    } else {
      WikiGamesStatsCard({
        totalGamesPlayed: this.uiState.data?.totalGamesPlayed ?? 0,
        currentStreak: this.uiState.data?.currentStreak ?? 0,
        bestStreak: this.uiState.data?.bestStreak ?? 0,
        averageScore: this.uiState.data?.averageScore ?? 0,
        onStatsCardClick: this.onStatsCardClick,
        onPlayGameCardClick: this.onPlayGameCardClick
      })
    }
  }
}

@ComponentV2
export struct WikiGamesStatsCard {
  @Param totalGamesPlayed: number = 0
  @Param currentStreak: number = 0
  @Param bestStreak: number = 0
  @Param averageScore: number = 0
  @Param showTitle: boolean = true
  @Event onStatsCardClick?: () => void
  @Event onPlayGameCardClick?: () => void

  @Builder
  private stat(kind: number) {
    Row() {
      Image(kind === 0 ? $r('app.media.baseline_extension_24') :
        kind === 1 ? $r('app.media.outline_motion_blur_24') :
        kind === 2 ? $r('app.media.filled_family_star_24') : $r('app.media.outline_sports_score_24'))
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive)).width(28).height(28)
      Column() {
        Text(kind === 0 ? this.totalGamesPlayed.toString() :
          kind === 1 ? (this.currentStreak === 0 ? '-' : this.currentStreak.toString()) :
          kind === 2 ? (this.bestStreak === 0 ? '-' : this.bestStreak.toString()) :
          (this.averageScore === 0 ? '-' : this.averageScore.toFixed(1).replace('.0', '')))
          .fontSize(16).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        Text(kind === 0 ? $r('app.plural.on_this_day_game_stats_games_played', this.totalGamesPlayed) :
          kind === 1 ? $r('app.string.on_this_day_game_stats_streak') :
          kind === 2 ? $r('app.string.activity_tab_game_stats_best_streak') :
          $r('app.string.on_this_day_game_stats_average_score'))
          .fontSize(12).fontColor(wikiTheme.primary)
      }.alignItems(HorizontalAlign.Start).margin({ left: 12 })
    }.layoutWeight(1).alignItems(VerticalAlign.Top)
  }

  @Builder
  private cardContent() {
        Column({ space: 16 }) {
          if (this.showTitle) {
            Row() {
              Text($r('app.string.activity_tab_game_stats')).fontSize(12)
                .fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary).layoutWeight(1)
              Image($r('app.media.ic_chevron_forward_white_24dp')).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.secondary)).width(24).height(24)
            }.width('100%')
          }
          Row({ space: 16 }) {
            this.stat(0)
            this.stat(1)
          }.width('100%')
          Blank().height(8)
          Row({ space: 16 }) {
            this.stat(2)
            this.stat(3)
          }.width('100%')
          if (this.totalGamesPlayed === 0) {
            Button($r('app.string.activity_tab_play_wiki_games'))
              .backgroundColor(wikiTheme.progressive).fontColor($r('app.color.white'))
              .margin({ top: 16 }).alignSelf(ItemAlign.Center)
              .onClick(() => this.onPlayGameCardClick?.())
          }
        }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
  }

  build() {
    WikiCard({ hasBorder: true, elevation: 0, shape: 12, action: this.onStatsCardClick,
      content: () => { this.cardContent() } }).width('100%')
  }
}

@ComponentV2
export struct OnThisDayGameLoginPromptCard {
  @Event onLogInClick: () => void

  @Builder
  private cardContent() {
      Column() {
        Text($r('app.string.on_this_day_game_stats_log_in_prompt_card_title'))
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        Text($r('app.string.on_this_day_game_stats_log_in_prompt_card_description'))
          .fontSize(14).fontColor(wikiTheme.primary).margin({ top: 8 })
        Button() {
          Row({ space: 6 }) {
            Image($r('app.media.ic_person_filled_24')).supportSvg2(true)
              .colorFilter(tintFilter($r('app.color.white'))).width(18).height(18)
            Text($r('app.string.on_this_day_game_stats_log_in_prompt_card_button'))
              .fontSize(14).fontColor($r('app.color.white'))
          }.padding({ left: 16, right: 16 })
        }.backgroundColor(wikiTheme.progressive).margin({ top: 16 }).onClick(() => this.onLogInClick())
      }.width('100%').padding({ top: 16, bottom: 24 }).alignItems(HorizontalAlign.Center)
  }

  build() {
    WikiCard({ hasBorder: true, elevation: 0, shape: 12,
      content: () => { this.cardContent() } }).width('100%')
  }
}

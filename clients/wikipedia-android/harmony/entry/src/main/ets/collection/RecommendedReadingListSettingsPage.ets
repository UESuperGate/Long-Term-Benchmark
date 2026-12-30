import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { CollectionStore } from './model/CollectionStore'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { WikiTopAppBar } from '../configuration/components/WikiTopAppBar/WikiTopAppBar'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { DiscoverFrequency, DiscoverSource, DiscoverSourceResult } from './model/RecommendedReadingListSettingsPage/SettingsState'
import { RecommendedReadingListSettingsPageViewModel } from './viewmodel/RecommendedReadingListSettingsPageViewModel'
import { recommendedSourceSession } from './model/RecommendedReadingListOnboardingPage/SourceSelectionState'

@Builder
export function RecommendedReadingListSettingsPageBuilder() {
  RecommendedReadingListSettingsPage()
}

@ComponentV2
export struct RecommendedReadingListSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: RecommendedReadingListSettingsPageViewModel = new RecommendedReadingListSettingsPageViewModel()

  private close(): void {
    if (this.vm.resetStatus === 'loading') {
      return
    }
    this.vm.generate()
    if (this.vm.resetStatus === 'success') {
      this.pathStack.pop()
    }
  }

  private toggleDiscover(): void {
    if (this.vm.enabled) {
      this.vm.showDisableDialog = true
    } else {
      this.vm.toggleDiscover(true)
    }
  }

  private toggleNotifications(): void {
    if (this.vm.notificationsEnabled) {
      this.vm.showNotificationDialog = true
    } else {
      this.vm.toggleNotification(true)
    }
  }

  private chooseSource(interests: boolean): void {
    this.pathStack.pushPathByName('RecommendedReadingListOnboardingPage',
      { fromSettings: true, startFromSourceSelection: !interests } as RoutePayload, (info: PopInfo) => {
        if (info.result === true) {
          this.vm.updateSource(recommendedSourceSession.source)
          return
        }
        const result: DiscoverSourceResult = info.result as DiscoverSourceResult
        if (result && result.changed && result.source) {
          this.vm.updateSource(result.source)
        }
      })
  }

  private sourceSubtitle(): Resource {
    if (this.vm.source === 'READING_LIST') {
      return $r('app.string.recommended_reading_list_settings_updates_base_subtitle_saved')
    }
    if (this.vm.source === 'HISTORY') {
      return $r('app.string.recommended_reading_list_settings_updates_base_subtitle_history')
    }
    return $r('app.string.recommended_reading_list_settings_updates_base_subtitle_interests')
  }

  private sourceSnackbar(): Resource {
    if (this.vm.source === 'READING_LIST') {
      return $r('app.string.recommended_reading_list_settings_updates_base_snackbar_saved')
    }
    if (this.vm.source === 'HISTORY') {
      return $r('app.string.recommended_reading_list_settings_updates_base_snackbar_history')
    }
    return $r('app.string.recommended_reading_list_settings_updates_base_snackbar_interests')
  }

  private frequencyLabel(frequency: DiscoverFrequency): Resource {
    if (frequency === 'DAILY') {
      return $r('app.string.recommended_reading_list_settings_updates_frequency_dialog_daily')
    }
    if (frequency === 'MONTHLY') {
      return $r('app.string.recommended_reading_list_settings_updates_frequency_dialog_monthly')
    }
    return $r('app.string.recommended_reading_list_settings_updates_frequency_dialog_weekly')
  }

  @Builder
  private icon(resource: Resource) {
    Image(resource).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
  }

  @Builder
  private settingsRow(icon: Resource, title: Resource, kind: string, onClick: () => void) {
    Row() {
      this.icon(icon)
      Column({ space: 4 }) {
        if (kind === 'frequency') {
          Text($r('app.string.recommended_reading_list_settings_updates_frequency',
            this.vm.frequency.toLowerCase())).fontSize(16).fontColor(wikiTheme.primary)
        } else {
          Text(title).fontSize(16).fontColor(wikiTheme.primary)
          if (kind === 'source') {
            Text(this.sourceSubtitle()).fontSize(12).fontColor(wikiTheme.secondary)
          } else if (kind === 'notification') {
            Text(this.vm.notificationsEnabled ?
              $r('app.string.recommended_reading_list_settings_notification_subtitle_enable') :
              $r('app.string.recommended_reading_list_settings_notifications_subtitle_disable'))
              .fontSize(12).fontColor(wikiTheme.secondary)
          }
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 16, right: 16 })
      if (kind === 'notification') {
        Toggle({ type: ToggleType.Switch, isOn: this.vm.notificationsEnabled })
          .selectedColor(wikiTheme.progressive)
          .onChange(() => this.toggleNotifications())
      }
    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .alignItems(VerticalAlign.Center).onClick(onClick)
  }

  @Builder
  private disabledContent() {
    Text($r('app.string.recommended_reading_list_settings_toggle_disable_message'))
      .fontSize(12).fontColor(wikiTheme.secondary)
      .width('100%').padding(16)
  }

  @Builder
  private articlesRow() {
    Row() {
      this.icon($r('app.media.newsstand_24dp'))
      TextInput({ text: this.vm.articleNumberText, placeholder: this.vm.articleNumber.toString() })
        .type(InputType.Number).width(56).height(56).fontColor(wikiTheme.primary)
        .backgroundColor(wikiTheme.paper).border({ width: 1, color: wikiTheme.border, radius: 4 })
        .onChange((value: string) => this.vm.changeArticleNumber(value))
        .margin({ left: 16, right: 8 })
      Text($r('app.string.recommended_reading_list_settings_articles'))
        .fontSize(16).fontColor(wikiTheme.primary)
    }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .alignItems(VerticalAlign.Center)
  }

  @Builder
  private enabledContent() {
    Scroll() {
      Column() {
        this.articlesRow()
        if (this.vm.frequencyVisible) {
          this.settingsRow($r('app.media.refresh_24dp'),
            $r('app.string.recommended_reading_list_settings_updates_frequency_weekly'), 'frequency',
            () => { this.vm.showFrequencyDialog = true })
        }
        Row().height(16)
        Divider().color(wikiTheme.border)
        this.settingsRow($r('app.media.build_24dp'),
          $r('app.string.recommended_reading_list_settings_updates_base_title'),
          'source', () => this.chooseSource(false))
        Divider().color(wikiTheme.border)
        if (this.vm.source === 'INTERESTS') {
          this.settingsRow($r('app.media.interests_24dp'),
            $r('app.string.recommended_reading_list_settings_interests'), 'interest',
            () => this.chooseSource(true))
          Divider().color(wikiTheme.border)
        }
        this.settingsRow($r('app.media.notifications_24dp'),
          $r('app.string.recommended_reading_list_settings_notifications_title'),
          'notification', () => this.toggleNotifications())
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
  }

  @Builder
  private frequencyDialog() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
        .onClick(() => { this.vm.showFrequencyDialog = false })
      Column({ space: 8 }) {
        ForEach(['DAILY', 'WEEKLY', 'MONTHLY'], (frequency: DiscoverFrequency) => {
          Row() {
            Radio({ value: frequency, group: 'frequency' })
              .checked(this.vm.frequency === frequency).radioStyle({ checkedBackgroundColor: wikiTheme.progressive })
            Text(this.frequencyLabel(frequency)).fontSize(16).fontColor(wikiTheme.primary)
              .margin({ left: 8 })
          }.width('100%').height(48).alignItems(VerticalAlign.Center)
            .justifyContent(FlexAlign.Start)
            .onClick(() => this.vm.changeFrequency(frequency))
        }, (frequency: DiscoverFrequency) => frequency)
      }.padding({ left: 16, right: 16, top: 8, bottom: 8 }).width('86%')
        .borderRadius(28).backgroundColor(wikiTheme.paper)
    }.width('100%').height('100%').alignContent(Alignment.Center)
  }

  @Builder
  private disableDialog() {
    WikipediaAlertDialog({
      title: $r('app.string.recommended_reading_list_settings_turn_off_dialog_title'),
      message: $r('app.string.recommended_reading_list_settings_turn_off_dialog_message',
        this.vm.frequency.toLowerCase()),
      confirmButtonText: $r('app.string.recommended_reading_list_settings_turn_off_dialog_negative_button'),
      dismissButtonText: $r('app.string.recommended_reading_list_settings_turn_off_dialog_positive_button'),
      onDismissRequest: () => { this.vm.showDisableDialog = false },
      onConfirmButtonClick: () => { this.vm.showDisableDialog = false },
      onDismissButtonClick: () => {
        this.vm.showDisableDialog = false
        this.vm.toggleDiscover(false)
      }
    })
  }

  @Builder
  private notificationDialog() {
    WikipediaAlertDialog({
      title: $r('app.string.recommended_reading_list_settings_notifications_dialog_title'),
      message: $r('app.string.recommended_reading_list_settings_notifications_dialog_message'),
      confirmButtonText: $r('app.string.recommended_reading_list_settings_notifications_dialog_negative_button'),
      dismissButtonText: $r('app.string.recommended_reading_list_settings_notifications_dialog_positive_button'),
      onDismissRequest: () => { this.vm.showNotificationDialog = false },
      onConfirmButtonClick: () => { this.vm.showNotificationDialog = false },
      onDismissButtonClick: () => {
        this.vm.showNotificationDialog = false
        this.vm.toggleNotification(false)
      }
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          WikiTopAppBar({
            title: $r('app.string.recommended_reading_list_settings_title'),
            onNavigationClick: () => this.close()
          })
          if (this.vm.resetStatus === 'loading') {
            Progress({ value: 0, type: ProgressType.Linear }).width('100%')
              .color(wikiTheme.progressive).backgroundColor(wikiTheme.border)
          } else if (this.vm.resetStatus === 'error') {
            Column() {
              WikiErrorView({ caught: this.vm.resetError, retryClickListener: () => this.vm.retry(),
                backClickListener: () => this.pathStack.pop() }).width('100%').height('100%')
            }.width('100%').layoutWeight(1)
          } else {
            Column() {
              Row() {
                Text($r('app.string.recommended_reading_list_settings_toggle'))
                  .fontSize(16).fontColor(wikiTheme.primary).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.vm.enabled })
                  .selectedColor(wikiTheme.progressive).onChange(() => this.toggleDiscover())
              }.width('100%').padding(16).borderRadius(16).backgroundColor(wikiTheme.background)
                .justifyContent(FlexAlign.Start)
                .onClick(() => this.toggleDiscover())
              if (this.vm.enabled) {
                this.enabledContent()
              } else {
                this.disabledContent()
              }
            }.width('100%').layoutWeight(1).alignItems(HorizontalAlign.Start)
          }
        }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
        if (this.vm.showFrequencyDialog) {
          this.frequencyDialog()
        }
        if (this.vm.showDisableDialog || this.vm.showNotificationDialog) {
          Stack() {
            Row().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
              .hitTestBehavior(HitTestMode.Block)
            if (this.vm.showDisableDialog) {
              this.disableDialog()
            } else {
              this.notificationDialog()
            }
          }.width('100%').height('100%').alignContent(Alignment.Center)
        }
        if (this.vm.showSourceUndo) {
          Stack({ alignContent: Alignment.BottomStart }) {
            Row() {
              Text(this.sourceSnackbar()).fontSize(14).fontColor(wikiTheme.paper).layoutWeight(1)
              Text($r('app.string.recommended_reading_list_settings_updates_base_snackbar_action'))
                .fontSize(14).fontColor(wikiTheme.paper).onClick(() => this.vm.undoSource())
            }.width('100%').padding(16).backgroundColor(wikiTheme.primary)
              .justifyContent(FlexAlign.Start)
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        CollectionStore.open(this.getUIContext().getHostContext() as common.UIAbilityContext)
        this.vm.initialize()
      })
      .onBackPressed(() => { this.close(); return true })
  }
}

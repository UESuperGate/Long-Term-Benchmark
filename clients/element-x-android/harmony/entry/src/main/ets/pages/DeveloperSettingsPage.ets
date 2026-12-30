import { pasteboard } from '@kit.BasicServicesKit'
import { ElementPreferencePage } from '../components/PreferencePage/PreferencePage'
import { ElementAppDeveloperSettingsView } from '../components/AppDeveloperSettingsView/AppDeveloperSettingsView'
import { ElementConfirmationDialog } from '../components/ConfirmationDialog/ConfirmationDialog'
import { ElementErrorDialog } from '../components/ErrorDialog/ErrorDialog'
import { ElementProgressDialog } from '../components/ProgressDialog/ProgressDialog'
import { ElementTextFieldDialog } from '../components/TextFieldDialog/TextFieldDialog'
import { elementTheme } from '../components/ElementTheme'
import { DeveloperSettingsPageViewModel } from './viewmodel/DeveloperSettingsPageViewModel'
import { DeveloperSettingsData, DatabaseSizeRow } from './model/DeveloperSettingsPage/DeveloperSettingsData'
import { ElementNoopExtraDeveloperOptionsRenderer } from '../components/NoopExtraDeveloperOptionsRenderer/NoopExtraDeveloperOptionsRenderer'

@Builder
export function DeveloperSettingsPageBuilder() { DeveloperSettingsPage() }

@ComponentV2
export struct DeveloperSettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: DeveloperSettingsPageViewModel = new DeveloperSettingsPageViewModel()

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }
  private copy(value: string): void {
    pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, value))
      .then(() => this.getUIContext().getPromptAction().showToast({ message: $r('app.string.common_copied_to_clipboard') }))
  }
  private back(): void { if (!this.vm.showLoader()) this.pathStack.pop() }

  @Builder
  private heading(label: ResourceStr) {
    Text(label).fontSize(14).fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.compound_text_secondary'))
      .padding({ left: 16, right: 16, top: 24, bottom: 8 })
  }

  @Builder
  private databaseSizeRows() {
    if (this.vm.databaseSizesLoading) {
      Text('Computing...').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
    } else if (this.vm.databaseSizes.length > 0) {
      Column() {
        ForEach(this.vm.databaseSizes, (row: DatabaseSizeRow) => {
          Text(row.name + ': ' + row.size).fontSize(14)
            .fontColor($r('app.color.compound_text_secondary'))
        }, (row: DatabaseSizeRow) => row.name + ':' + row.size)
      }.alignItems(HorizontalAlign.Start)
    } else {
      Text('Unknown').fontSize(14).fontColor($r('app.color.compound_text_secondary'))
    }
  }

  @Builder
  private cacheContent() {
    this.heading('Cache')
    Column({ space: 4 }) {
      Text('Database sizes').fontSize(16).fontColor($r('app.color.compound_text_primary'))
      this.databaseSizeRows()
    }.width('100%').alignItems(HorizontalAlign.Start).padding(16)
    DeveloperSettingsRow({ label: 'Vacuum stores', uiOnClick: () => this.vm.vacuumStores() })
    Row() {
      Text('Clear cache').fontSize(16).fontColor($r('app.color.compound_text_primary')).layoutWeight(1)
      if (this.vm.cacheLoading || this.vm.clearCacheAction === 'loading') {
        LoadingProgress().width(20).height(20)
      } else {
        Text(this.vm.cacheSize).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
      }
    }.width('100%').constraintSize({ minHeight: 56 }).padding(16)
      .onClick(() => { if (this.vm.clearCacheAction !== 'loading') this.vm.clearCache() })
  }

  @Builder
  private content() {
    Column() {
      ElementAppDeveloperSettingsView({ state: this.vm.appSettings })
      this.heading('Session')
      DeveloperSettingsRow({ label: 'DeviceId', detail: this.vm.deviceId,
        uiOnClick: () => this.copy(this.vm.deviceId) })
      this.heading($r('app.string.screen_notification_settings_title'))
      DeveloperSettingsRow({ label: 'Push rules', uiOnClick: () => this.vm.openPushRules() })
      DeveloperSettingsRow({ label: $r('app.string.troubleshoot_notifications_entry_point_push_history_title'),
        uiOnClick: () => this.pathStack.pushPathByName('PushHistoryPage', null) })
      this.heading('Room list')
      DeveloperSettingsRow({ label: 'Mark all rooms as read',
        detail: 'This will send a private read receipt and a read marker in every room you are part of. It is a long running operation that might get rate limited. It will run in the background but the app must be alive for it to finish.',
        uiEnabled: !this.vm.showLoader(), uiOnClick: () => this.vm.requestMarkAllRead() })
      if (this.vm.isEnterpriseBuild) {
        this.heading('Theme')
        DeveloperSettingsRow({ label: 'Change brand color', uiOnClick: () => this.vm.openColorPicker() })
        DeveloperSettingsRow({ label: 'Reset brand color', uiOnClick: () => this.vm.resetBrandColor() })
      }
      this.cacheContent()
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        ElementPreferencePage({ title: this.str($r('app.string.common_developer_options')),
          onBackClick: () => this.back(), content: () => { this.content() } })
        if (this.vm.markAllRoomsAsReadAction === 'confirming') {
          ElementConfirmationDialog({ title: 'Are you sure you want to mark all the rooms as read?',
            content: '', submitText: this.str($r('app.string.action_yes')),
            onSubmitClick: () => this.vm.confirmMarkAllRead(),
            onDismiss: () => this.vm.dismissMarkAllRead() })
        }
        if (this.vm.pushRulesAction === 'error') {
          ElementErrorDialog({ content: this.vm.pushRulesError || this.str($r('app.string.error_unknown')),
            onSubmit: () => this.vm.dismissPushRulesError() })
        }
        if (this.vm.error) {
          ElementErrorDialog({ content: this.vm.error, onSubmit: () => this.vm.dismissError() })
        }
        if (this.vm.pushRulesAction === 'success') {
          Column() {
            Text('Push rules').fontSize(20)
            Scroll() { Text(this.vm.pushRules).fontSize(12) }
              .height('70%')
            Button('Close').onClick(() => this.vm.dismissPushRules())
          }.width('90%').padding(16).backgroundColor(elementTheme.canvas())
        }
        ElementNoopExtraDeveloperOptionsRenderer()
        if (this.vm.showLoader()) ElementProgressDialog()
        if (this.vm.showColorPicker) {
          ElementTextFieldDialog({ title: 'Change brand color', value: this.vm.brandColor,
            placeholder: '#RRGGBB', onSubmit: (color: string) => this.vm.chooseBrandColor(color),
            onDismissRequest: () => this.vm.dismissColorPicker() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        const data = ctx.pathInfo.param as DeveloperSettingsData
        if (data) this.vm.load(data)
        this.vm.refresh()
      })
  }
}

@ComponentV2
struct DeveloperSettingsRow {
  @Param label: ResourceStr = ''
  @Param detail: ResourceStr = ''
  @Param uiEnabled: boolean = true
  @Event uiOnClick: () => void = () => {}
  build() {
    Column({ space: 4 }) {
      Text(this.label).fontSize(16).fontColor($r('app.color.compound_text_primary'))
      if (this.detail) Text(this.detail).fontSize(14).fontColor($r('app.color.compound_text_secondary'))
    }.width('100%').alignItems(HorizontalAlign.Start).constraintSize({ minHeight: 56 })
      .padding({ left: 16, right: 16, top: 8, bottom: 8 })
      .opacity(this.uiEnabled ? 1 : 0.4).onClick(() => {
        if (this.uiEnabled) this.uiOnClick()
      })
  }
}

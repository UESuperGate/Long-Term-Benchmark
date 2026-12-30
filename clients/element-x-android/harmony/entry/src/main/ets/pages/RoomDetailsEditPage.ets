import { AvatarData } from '../components/Avatar/AvatarModels'
import { ElementTopAppBar } from '../components/TopAppBar/TopAppBar'
import { ElementBackButton } from '../components/BackButton/BackButton'
import { ElementButton } from '../components/Button/Button'
import { ElementTextField } from '../components/TextField/TextField'
import { ElementAvatarPickerView } from '../components/AvatarPickerView/AvatarPickerView'
import { elementTheme } from '../components/ElementTheme'
import { RoomDetailsEditPageViewModel } from './viewmodel/RoomDetailsEditPageViewModel'
import { RoomDetailsEditParams } from './model/RoomDetailsEditPage/RoomDetailsEditModels'
import { AvatarActionBottomSheet, AvatarActionType } from './components/AvatarActionBottomSheet/AvatarActionBottomSheet'
import { ElementSaveChangesDialog } from './components/SaveChangesDialog/SaveChangesDialog'
import { ElementProgressDialog } from './components/ProgressDialog/ProgressDialog'
import { ElementAsyncActionErrorDialog } from './components/ErrorDialog8/ErrorDialog8'

@Builder
export function RoomDetailsEditPageBuilder() { RoomDetailsEditPage() }

@ComponentV2
export struct RoomDetailsEditPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: RoomDetailsEditPageViewModel = new RoomDetailsEditPageViewModel()
  @Local avatarSheetOpen: boolean = false

  @Monitor('vm.saveState')
  private saveFinished(): void {
    if (this.vm.saveState === 'success') this.pathStack.pop()
  }

  private str(id: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(id.id) ?? ''
  }

  private back(): boolean {
    if (this.vm.backShouldPop()) this.pathStack.pop()
    return true
  }

  @Builder
  private backButton() {
    ElementBackButton({ uiOnClick: () => this.back() })
  }

  @Builder
  private saveAction() {
    ElementButton({ text: $r('app.string.action_save'), variant: 'Text',
      uiEnabled: this.vm.saveButtonEnabled(), uiOnClick: () => this.vm.save() })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          ElementTopAppBar({ titleStr: this.str($r('app.string.screen_room_details_edit_room_title')),
            navigationIcon: () => { this.backButton() }, actions: () => { this.saveAction() } })
          Scroll() {
            Column() {
              ElementAvatarPickerView({ state: { id: this.vm.roomId, name: this.vm.rawName,
                url: this.vm.avatarUrl || undefined, size: 80 } as AvatarData,
                uiEnabled: this.vm.canChangeAvatar,
                uiOnClick: () => { this.avatarSheetOpen = true } })
                .margin({ top: 24, bottom: 32 })
              ElementTextField({ label: this.str($r('app.string.common_name')),
                value: this.vm.rawName,
                placeholder: this.str($r('app.string.common_room_name_placeholder')),
                singleLine: true, readOnly: !this.vm.canChangeName,
                onValueChange: (value: string) => this.vm.updateName(value) })
              ElementTextField({ label: this.str($r('app.string.common_topic')),
                value: this.vm.topic,
                placeholder: this.str(this.vm.isSpace ?
                  $r('app.string.common_space_topic_placeholder') : $r('app.string.common_topic_placeholder')),
                maxLines: 10, readOnly: !this.vm.canChangeTopic,
                onValueChange: (value: string) => this.vm.updateTopic(value) })
                .margin({ top: 32 })
            }.width('100%').alignItems(HorizontalAlign.Center)
              .padding({ left: 16, right: 16 })
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.avatarSheetOpen) {
          AvatarActionBottomSheet({ actions: ['takePhoto', 'choosePhoto', 'remove'],
            onSelectAction: (action: AvatarActionType) => {
              if (action === 'remove') this.vm.updateAvatar('')
            }, onDismiss: () => { this.avatarSheetOpen = false } })
        }
        if (this.vm.saveState === 'confirming') {
          ElementSaveChangesDialog({ onSaveClick: () => this.vm.save(),
            onDiscardClick: () => { this.vm.closeDialog(); this.pathStack.pop() },
            onDismiss: () => this.vm.closeDialog() })
        }
        if (this.vm.saveState === 'loading') {
          ElementProgressDialog({ text: this.str($r('app.string.action_save')) })
        } else if (this.vm.saveState === 'failure') {
          ElementAsyncActionErrorDialog({ content: this.str($r('app.string.error_unknown')),
            onErrorDismiss: () => this.vm.closeDialog() })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(elementTheme.canvas())
      .onBackPressed(() => this.back())
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.load(ctx.pathInfo.param as RoomDetailsEditParams)
      })
  }
}

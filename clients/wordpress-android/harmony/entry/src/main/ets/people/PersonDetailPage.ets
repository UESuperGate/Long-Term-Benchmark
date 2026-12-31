import { PeopleManagementActivityDialog } from './components/PeopleManagementActivityDialog/PeopleManagementActivityDialog'
import { PersonDetailData, PersonDetailRole, PersonDetailPageViewModel } from './viewmodel/PersonDetailPageViewModel'

@Builder
export function PersonDetailPageBuilder() { PersonDetailPage() }

// The host supplies the selected person and forwards changes to the people service.
@ComponentV2
export struct PersonDetailContent {
  @Param person: PersonDetailData = { id: '', displayName: '', username: '', avatarUrl: '', type: 'USER',
    role: '', roleLabel: '', subscribedText: '', isCurrentUser: false, canPromote: false, canRemove: false, roles: [] }
  @Event onBack: () => void = () => {}
  @Event onRemove: (personId: string) => void = () => {}
  @Event onRoleChange: (personId: string, role: string) => void = () => {}
  @Local showRoles: boolean = false
  @Local pageWidth: number = 0
  @Local vm: PersonDetailPageViewModel = new PersonDetailPageViewModel()
  private removeDialogId: number = -1

  aboutToAppear(): void { this.vm.initialize(this.person) }
  @Monitor('person') onPersonChanged(): void { this.vm.initialize(this.person) }

  private closeRemoveDialog(): void {
    if (this.removeDialogId >= 0) {
      this.getUIContext().getPromptAction().closeCustomDialog(this.removeDialogId)
      this.removeDialogId = -1
    }
  }

  private openRemoveDialog(): void {
    this.getUIContext().getPromptAction().openCustomDialog({
      builder: () => { this.removeDialogContent() },
      alignment: DialogAlignment.Center,
      autoCancel: true,
      width: Math.max(Math.min(this.pageWidth - 48, 560), 280),
      cornerRadius: 4,
      backgroundColor: $r('app.color.m3_sys_color_light_surface'),
      backgroundBlurStyle: BlurStyle.NONE
    }).then((id: number) => { this.removeDialogId = id }).catch(() => {})
  }

  private confirmRemove(): void {
    this.closeRemoveDialog()
    // TODO(data-layer): network remove, toast, list refresh; host handles via onRemove.
    this.onRemove(this.person.id)
  }

  @Builder private removeDialogContent() {
    PeopleManagementActivityDialog({
      displayName: this.person.displayName,
      personType: this.person.type,
      onCancel: () => { this.closeRemoveDialog() },
      onConfirm: () => { this.confirmRemove() }
    })
  }

  @Builder private roleDialog() {
    Column() {
      Text($r('app.string.role')).fontSize(20).fontWeight(FontWeight.Medium).width('100%').padding(16)
      List() {
        // FOREACH-KEY: role name is unique per person detail fetch
        ForEach(this.person.roles, (role: PersonDetailRole) => {
          ListItem() {
            Row() {
              Radio({ value: role.name, group: 'person-role' }).checked(this.vm.chosenRole === role.name)
                .onChange((checked: boolean) => { if (checked) this.vm.selectRole(role.name) })
              Text(role.label).layoutWeight(1).margin({ left: 16 })
            }.width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
              .onClick(() => this.vm.selectRole(role.name))
          }
        }, (role: PersonDetailRole) => role.name + ':' + this.vm.chosenRole)
      }.constraintSize({ maxHeight: 360 }).width('100%')
      Row() {
        Blank()
        Button($r('app.string.cancel')).type(ButtonType.Normal).onClick(() => { this.showRoles = false })
        Button($r('app.string.ok')).type(ButtonType.Normal).onClick(() => {
          this.vm.applyRole(this.person.roles)
          this.showRoles = false
          // TODO(data-layer): host dispatches the role change and handles failure.
          this.onRoleChange(this.person.id, this.vm.currentRole)
        })
      }.width('100%').padding(16)
    }.width('100%')
  }

  build() {
    Column() {
      Row() {
        Text('‹').fontSize(28).onClick(() => this.onBack()).accessibilityText($r('app.string.back'))
          .accessibilityDescription($r('app.string.back'))
        Blank()
        if (!this.person.isCurrentUser && this.person.canRemove) {
          Text($r('app.string.button_delete')).onClick(() => { this.openRemoveDialog() })
        }
      }.width('100%').height(56).padding({ left: 16, right: 16 })
      Row() {
        if (this.person.avatarUrl) {
          Image(this.person.avatarUrl).width(40).height(40).borderRadius(20)
        } else {
          Circle().width(40).height(40).fill($r('app.color.start_window_background'))
        }
        Column() {
          Text(this.person.displayName).fontSize(20).fontWeight(FontWeight.Bold).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.person.username) { Text('@' + this.person.username).fontSize(16).maxLines(1) }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 16 })
      }.width('100%').padding(16)
      if (this.person.type === 'USER') {
        Column() {
          Text($r('app.string.role'))
          Text(this.vm.currentRoleLabel).fontSize(12).maxLines(1)
        }.alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center).width('100%').height(72)
          .padding({ left: 16, right: 16 })
          .opacity(!this.person.isCurrentUser && this.person.canPromote ? 1 : 0.5)
          .onClick(() => {
            if (!this.person.isCurrentUser && this.person.canPromote && this.vm.currentRole) {
              this.vm.chosenRole = this.vm.currentRole
              this.showRoles = true
            }
          })
          .bindSheet(this.showRoles, this.roleDialog(), { showClose: false, onDisappear: () => { this.showRoles = false } })
        Divider().width('100%')
      }
      if (this.person.type === 'FOLLOWER' || this.person.type === 'EMAIL_FOLLOWER') {
        Column() {
          if (this.person.type === 'FOLLOWER') { Text($r('app.string.title_subscriber')) }
          else { Text($r('app.string.title_email_subscriber')) }
          Text(this.person.subscribedText).fontSize(12).maxLines(1)
        }.width('100%').height(72).padding({ left: 16, right: 16 })
          .alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Center)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .onAreaChange((_old: Area, area: Area) => { this.pageWidth = area.width as number })
  }
}

@ComponentV2
export struct PersonDetailPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local person: PersonDetailData = { id: '', displayName: '', username: '', avatarUrl: '', type: 'USER',
    role: '', roleLabel: '', subscribedText: '', isCurrentUser: false, canPromote: false, canRemove: false, roles: [] }
  build() {
    NavDestination() {
      PersonDetailContent({
        person: this.person,
        onBack: () => this.pathStack.pop(),
        onRemove: (_personId: string) => {
          // TODO(data-layer): remove person remotely, show person_removed toast, refresh people list.
          this.pathStack.pop()
        }
      })
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      // TODO(data-layer): host must supply selected person, site capabilities and role data.
      const value = ctx.pathInfo.param as PersonDetailData | undefined
      if (value && value.id) { this.person = value }
    })
  }
}

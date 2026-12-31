import { PeopleInvitePageViewModel } from './viewmodel/PeopleInvitePageViewModel'

// PeopleManagementShell supplies the current site's roles and network-backed actions.
@ComponentV2
export struct PeopleInvitePage {
  @Event onNavigate: (name: string) => void = () => {}
  @Param roles: string[] = []
  @Param initialRole: string = ''
  @Param linksState: string = 'hidden' // hidden, loading, retry, generate, available
  @Param linksRoles: string[] = []
  @Param linksRole: string = ''
  @Param expiry: string = ''
  @Param operationInProgress: boolean = false
  @Event onBack: () => void = () => {}
  @Event onSend: (users: string[], role: string, message: string) => void = () => {}
  @Event onRoleChanged: (role: string, users: string[]) => void = () => {}
  @Event onLearnMore: () => void = () => {}
  @Event onGenerateLink: () => void = () => {}
  @Event onRetryLink: () => void = () => {}
  @Event onShareLink: (role: string) => void = () => {}
  @Event onDisableLink: () => void = () => {}
  @Event onLinkRoleChanged: (role: string) => void = () => {}
  @Local private vm: PeopleInvitePageViewModel = new PeopleInvitePageViewModel()
  @Local private showRoles: boolean = false
  @Local private showLinkRoles: boolean = false
  @Local private showDisable: boolean = false

  private role(): string { return this.vm.role || this.initialRole || this.roles[0] || '' }
  private send(): void {
    this.vm.addEntry()
    if (this.vm.users.length === 0) { this.vm.missingUsers = true; return }
    this.vm.missingUsers = false
    // TODO(data-layer): validation and sending require the site's authenticated service.
    this.onSend(this.vm.users, this.role(), this.vm.message)
  }

  @Builder private roleSheet(link: boolean) {
    Column() {
      Text($r('app.string.role')).fontSize(20).width('100%').padding(16)
      ForEach(link ? this.linksRoles : this.roles, (item: string) => {
        Text(item).width('100%').padding(16).onClick(() => {
          if (link) { this.showLinkRoles = false; this.onLinkRoleChanged(item) }
          else { this.vm.role = item; this.showRoles = false; this.onRoleChanged(item, this.vm.users) }
        })
      }, (item: string) => item)
      Button($r('app.string.cancel')).onClick(() => { this.showRoles = false; this.showLinkRoles = false })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Row() {
        Text('‹').fontSize(28).onClick(() => this.onBack())
          .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
        Text($r('app.string.invite_users')).fontSize(20).layoutWeight(1).margin({ left: 16 })
        Text($r('app.string.send')).enabled(!this.operationInProgress).onClick(() => this.send())
      }.width('100%').height(56).padding({ left: 16, right: 16 })
      Scroll() {
        Column() {
          Column() {
            TextInput({ text: this.vm.entry, placeholder: $r('app.string.invite_names_title') })
              .width('100%').backgroundColor($r('sys.color.background_primary'))
              .border({ width: 1, color: $r('sys.color.font_secondary') })
              .onChange((value: string) => { this.vm.entry = value })
              .onSubmit(() => { this.vm.addEntry() })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.vm.users, (user: string) => {
                Row() {
                  Text(user)
                  Text(' ×').onClick(() => this.vm.remove(user))
                    .accessibilityText($r('app.string.delete')).accessibilityDescription($r('app.string.delete'))
                }.padding(8).margin({ top: 8, right: 8 }).borderRadius(16)
                  .backgroundColor($r('sys.color.comp_background_secondary'))
              }, (user: string) => user)
            }.width('100%')
            Text($r('app.string.invite_message_usernames_limit')).fontSize(12).padding({ left: 12, right: 12 })
            if (this.vm.missingUsers) { Text($r('app.string.invite_error_no_usernames')).fontColor($r('sys.color.warning')) }
          }.width('100%').margin({ top: 12, bottom: 16 }).alignItems(HorizontalAlign.Start)
          Text($r('app.string.role')).fontSize(12)
          Row() {
            Text(this.role()).layoutWeight(1)
            if (this.roles.length > 1) { Text('⌄') }
          }.width('100%').height(56).padding(12).justifyContent(FlexAlign.Start)
            .border({ width: 1, color: $r('sys.color.font_secondary') })
            .onClick(() => { if (this.roles.length > 1) this.showRoles = true })
            .bindSheet(this.showRoles!!, this.roleSheet(false), { showClose: false, backgroundColor: $r('sys.color.background_primary') })
          Text($r('app.string.people_learn_more_about_roles')).fontSize(12)
            .padding({ top: 2, bottom: 2, left: 12, right: 12 }).onClick(() => this.onLearnMore())
          TextArea({ text: this.vm.message, placeholder: $r('app.string.invite_message_title') })
            .width('100%').height(112).margin({ top: 24 })
            .maxLength(500).backgroundColor($r('sys.color.background_primary'))
            .border({ width: 1, color: $r('sys.color.font_secondary') })
            .onChange((value: string) => { this.vm.message = value })
          Row() {
            Text($r('app.string.people_optional_custom_message_helper_text')).fontSize(12).layoutWeight(1)
            Text(`${this.vm.message.length}/500`).fontSize(12)
          }.width('100%').padding({ left: 12, right: 12, bottom: 24 })
          if (this.linksState !== 'hidden') {
            Divider().width('100%').margin({ bottom: 24 })
            Text($r('app.string.invite_links_section_title')).fontSize(16)
            if (this.linksState === 'loading') {
              Row() { LoadingProgress().width(36).height(36) }.width('100%').justifyContent(FlexAlign.Center)
            } else if (this.linksState === 'retry') {
              Button($r('app.string.invite_links_get_status_retry')).width('100%').onClick(() => this.onRetryLink())
            } else if (this.linksState === 'generate') {
              Button($r('app.string.invite_links_generate')).width('100%').enabled(!this.operationInProgress)
                .onClick(() => this.onGenerateLink())
            } else if (this.linksState === 'available') {
              Button($r('app.string.invite_links_share_invite_link')).width('100%').enabled(!this.operationInProgress)
                .onClick(() => this.onShareLink(this.linksRole))
              Row() { Text(this.linksRole).layoutWeight(1); if (this.linksRoles.length > 1) { Text('⌄') } }
                .width('100%').height(56).padding(12).margin({ top: 8 }).justifyContent(FlexAlign.Start)
                .border({ width: 1, color: $r('sys.color.font_secondary') })
                .onClick(() => { if (this.linksRoles.length > 1 && !this.operationInProgress) this.showLinkRoles = true })
                .bindSheet(this.showLinkRoles!!, this.roleSheet(true), { showClose: false, backgroundColor: $r('sys.color.background_primary') })
              Row() {
                Button($r('app.string.invite_links_disable_invite_link')).enabled(!this.operationInProgress)
                  .onClick(() => { this.showDisable = true })
                Text(this.expiry).fontSize(12).margin({ left: 16 })
              }.width('100%').margin({ top: 12 })
            }
            Text($r('app.string.invite_links_helper_text')).fontSize(12).padding({ top: 8, bottom: 16 })
          }
        }.width('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Start)
      }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .bindSheet(this.showDisable!!, this.disableSheet(), { showClose: false, backgroundColor: $r('sys.color.background_primary') })
  }

  @Builder private disableSheet() {
    Column({ space: 16 }) {
      Text($r('app.string.invite_links_disable_dialog_title')).fontSize(20)
      Text($r('app.string.invite_links_disable_dialog_message'))
      Row({ space: 16 }) {
        Button($r('app.string.cancel')).onClick(() => { this.showDisable = false })
        Button($r('app.string.disable')).onClick(() => { this.showDisable = false; this.onDisableLink() })
      }
    }.width('100%').padding(24).alignItems(HorizontalAlign.Start)
  }
}

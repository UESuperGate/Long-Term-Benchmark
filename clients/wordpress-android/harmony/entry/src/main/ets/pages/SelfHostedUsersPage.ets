import { SelfHostedUser, SelfHostedUsersPageViewModel } from './viewmodel/SelfHostedUsersPageViewModel'

interface AvatarArgs { user: SelfHostedUser }
interface DetailItemArgs { label: Resource; value: string; multiline: boolean }

@Builder
export function SelfHostedUsersPageBuilder() { SelfHostedUsersPage() }

@ComponentV2
export struct SelfHostedUsersPage {
  @Local private vm: SelfHostedUsersPageViewModel = new SelfHostedUsersPageViewModel()
  private pathStack: NavPathStack = new NavPathStack()

  private close(): void { if (!this.vm.back()) { this.pathStack.pop() } }

  @Builder
  Avatar(args: AvatarArgs) {
    if (args.user.avatarUrl) {
      Image(args.user.avatarUrl).width(48).height(48).borderRadius(24).objectFit(ImageFit.Contain)
    } else {
      Image($r('app.media.ic_user_placeholder_primary_24')).width(48).height(48)
    }
  }

  @Builder
  DetailItem(args: DetailItemArgs) {
    Column() {
      Text(args.label).fontSize(14).fontWeight(FontWeight.Medium)
      Text(args.value).fontSize(16).maxLines(args.multiline ? 10 : 1).textOverflow({ overflow: TextOverflow.Ellipsis })
    }.alignItems(HorizontalAlign.Start).width('100%').margin({ bottom: 16 })
  }

  @Builder
  Detail() {
    if (this.vm.selected) {
    Scroll() {
      Row() {
        Column() { this.Avatar({ user: this.vm.selected! }) }.onClick(() => this.vm.openAvatar())
        Column() {
          Text($r('app.string.name')).fontSize(22).margin({ bottom: 16 })
          this.DetailItem({ label: $r('app.string.username'), value: this.vm.selected!.username, multiline: false })
          this.DetailItem({ label: $r('app.string.role'), value: this.vm.selected!.roles, multiline: false })
          this.DetailItem({ label: $r('app.string.first_name'), value: this.vm.selected!.firstName, multiline: false })
          this.DetailItem({ label: $r('app.string.last_name'), value: this.vm.selected!.lastName, multiline: false })
          this.DetailItem({ label: $r('app.string.nickname'), value: this.vm.selected!.nickname, multiline: false })
          Divider().margin({ bottom: 16 })
          Text($r('app.string.contact_info')).fontSize(22).margin({ bottom: 16 })
          this.DetailItem({ label: $r('app.string.email'), value: this.vm.selected!.email, multiline: false })
          this.DetailItem({ label: $r('app.string.website'), value: this.vm.selected!.website, multiline: false })
          Divider().margin({ bottom: 16 })
          Text($r('app.string.about_the_user')).fontSize(22).margin({ bottom: 16 })
          if (this.vm.selected!.biography) { this.DetailItem({ label: $r('app.string.biographical_info'), value: this.vm.selected!.biography, multiline: true }) }
          else {
            Text($r('app.string.biographical_info')).fontSize(14).fontWeight(FontWeight.Medium)
            Text($r('app.string.biographical_info_empty')).fontSize(16)
          }
          Divider().margin({ top: 16, bottom: 16 })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 16 })
      }.alignItems(VerticalAlign.Top).padding(16).width('100%')
    }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button(this.vm.state === 'avatar' ? '×' : '‹').backgroundColor(Color.Transparent)
            .fontColor($r('app.color.design_default_color_on_surface')).onClick(() => this.close())
          if (this.vm.state === 'detail' && this.vm.selected) {
            Text(this.vm.selected.name).fontSize(22).layoutWeight(1)
          } else if (this.vm.state !== 'avatar') {
            Text($r('app.string.users')).fontSize(22).layoutWeight(1)
          }
        }.width('100%').height(64)
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(40).height(40); Text($r('app.string.loading')) }
            .justifyContent(FlexAlign.Center).width('100%').layoutWeight(1)
        } else if (this.vm.state === 'offline' || this.vm.state === 'empty') {
          Column() {
            if (this.vm.state === 'offline') {
              Text($r('app.string.no_network_message')).fontSize(22)
              Button($r('app.string.retry')).margin({ top: 16 }).onClick(() => this.vm.load())
            } else { Text($r('app.string.no_users')).fontSize(22) }
          }.justifyContent(FlexAlign.Center).width('100%').layoutWeight(1)
        } else if (this.vm.state === 'avatar' && this.vm.selected) {
          Image(this.vm.selected.avatarUrl ?? '').objectFit(ImageFit.Contain).width('100%').layoutWeight(1)
        } else if (this.vm.state === 'detail' && this.vm.selected) {
          this.Detail()
        } else {
          List() {
            ForEach(this.vm.users, (user: SelfHostedUser) => {
              ListItem() {
                Row() {
                  this.Avatar({ user: user })
                  Column() {
                    Text(user.name).fontSize(16)
                    Text(user.username).fontSize(14).margin({ top: 2 })
                    if (user.roles) { Text(user.roles).fontSize(14).margin({ top: 2 }) }
                  }.alignItems(HorizontalAlign.Start).margin({ left: 16 }).layoutWeight(1)
                }.width('100%').padding(16).onClick(() => this.vm.select(user))
              }
            }, (user: SelfHostedUser) => `${user.id}-${user.name}-${user.username}-${user.roles}`)
          }.divider({ strokeWidth: 1 }).layoutWeight(1).width('100%')
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; this.vm.load() })
      .onBackPressed(() => this.vm.back())
  }
}

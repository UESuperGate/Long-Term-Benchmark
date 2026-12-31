@Builder
export function BlockedUsersPageBuilder() {
  BlockedUsersPage()
}

@ComponentV2
export struct BlockedUsersPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private selecting: boolean = false
  @Local private query: string = ''

  private goBack(): void {
    if (this.selecting) {
      this.selecting = false
      this.query = ''
    } else {
      this.pathStack.pop()
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(24).height(24)
            .onClick(() => this.goBack())
          Text($r('app.string.BlockedUsersActivity__blocked_users'))
            .fontSize(20).fontWeight(FontWeight.Medium).margin({ left: 32 })
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        if (this.selecting) {
          TextInput({ placeholder: $r('app.string.BlockedUsersActivity__add_blocked_user'), text: this.query })
            .onChange((value: string) => { this.query = value })
            .margin({ left: 16, right: 16, top: 4, bottom: 12 }).height(44)
          // TODO(data-layer): ContactSelectionListFragment and recipient lookup.
        } else {
          Column() {
            Text($r('app.string.BlockedUsersActivity__add_blocked_user')).padding({ top: 8 })
            Text($r('app.string.BlockedUsersActivity__blocked_users_will'))
              .fontColor($r('app.color.signal_text_secondary')).padding({ bottom: 8 })
          }.width('100%').padding({ left: 16, right: 16 })
          .alignItems(HorizontalAlign.Start).onClick(() => { this.selecting = true })
          Text($r('app.string.BlockedUsersActivity__blocked_users'))
            .fontWeight(FontWeight.Bold).width('100%').constraintSize({ minHeight: 48 })
            .padding({ left: 16, right: 16, top: 16, bottom: 12 })
          // TODO(data-layer): replace initial empty list with blocked recipients.
          Text($r('app.string.BlockedUsersActivity__no_blocked_users'))
            .margin({ top: 20 }).alignSelf(ItemAlign.Center)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_background_primary'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
    .onBackPressed(() => {
      if (this.selecting) { this.goBack(); return true }
      return false
    })
  }
}

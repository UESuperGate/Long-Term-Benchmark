import { PersonalizationCard, PersonalizationShortcut, PersonalizationPageViewModel } from './viewmodel/PersonalizationPageViewModel';

@Builder
export function PersonalizationPageBuilder() { PersonalizationPage() }

@ComponentV2
export struct PersonalizationPage {
  @Local vm: PersonalizationPageViewModel = new PersonalizationPageViewModel();
  @Local selectedTabIndex: number = 0;
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    this.vm.load();
  }

  @Builder
  cardRow(card: PersonalizationCard) {
    Column() {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text(card.title).fontSize(16)
          Text(card.description).fontSize(13).fontColor($r('app.color.gray_70'))
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({ top: 12, bottom: 12 })
        Toggle({ type: ToggleType.Switch, isOn: card.enabled })
          .onChange((value: boolean) => { this.vm.toggleCard(card.id, value); })
      }.width('100%').padding({ left: 16, right: 16 })
      Divider().strokeWidth(0.5).color($r('app.color.gray_20'))
    }.width('100%').onClick(() => { this.vm.toggleCard(card.id, !card.enabled); })
  }

  @Builder
  shortcutRow(item: PersonalizationShortcut) {
    Row({ space: 16 }) {
      Image(item.icon).width(24).height(24)
      Text(item.title).fontSize(16).layoutWeight(1)
      Button(item.active ? '−' : '+').width(32).height(32).padding(0)
        .backgroundColor(Color.Transparent)
        .fontColor(item.active ? $r('app.color.red_50') : $r('app.color.jetpack_green_50'))
        .onClick(() => this.vm.toggleShortcut(item.id))
    }.width('100%').padding({ left: 12, right: 16, top: 12, bottom: 12 })
      .border({ width: 1, color: $r('app.color.gray_20') }).borderRadius(10)
      .margin({ top: 6, bottom: 6 })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').backgroundColor(Color.Transparent).fontColor($r('app.color.gray_100'))
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.personalization_screen_title')).fontSize(22).layoutWeight(1)
        }.width('100%')
        Row() {
          Text($r('app.string.personalization_screen_cards_tab_title')).textAlign(TextAlign.Center)
            .layoutWeight(1).padding(16).fontWeight(this.selectedTabIndex === 0 ? FontWeight.Medium : FontWeight.Normal)
            .onClick(() => { this.selectedTabIndex = 0; })
          Text($r('app.string.personalization_screen_shortcuts_tab_title')).textAlign(TextAlign.Center)
            .layoutWeight(1).padding(16).fontWeight(this.selectedTabIndex === 1 ? FontWeight.Medium : FontWeight.Normal)
            .onClick(() => { this.selectedTabIndex = 1; })
        }.width('100%')
        Divider().color($r('app.color.gray_20'))
        Scroll() {
          Column() {
            if (this.selectedTabIndex === 0) {
              Text($r('app.string.personalization_screen_tab_cards_description')).fontSize(14)
                .fontWeight(FontWeight.Medium).width('100%').padding({ left: 16, right: 16 })
              ForEach(this.vm.cards, (card: PersonalizationCard) => { this.cardRow(card) },
                (card: PersonalizationCard) => card.id + String(card.enabled))
              Text($r('app.string.personalization_screen_tab_cards_footer_cards')).fontSize(13)
                .width('100%').padding({ top: 8, left: 16, right: 16 })
            } else {
              if (this.vm.shortcuts.some((item: PersonalizationShortcut) => item.active)) {
                Text($r('app.string.personalization_screen_tab_shortcuts_active_shortcuts')).fontSize(14)
                  .fontWeight(FontWeight.Medium).width('100%').padding({ left: 16, right: 16, bottom: 8 })
                ForEach(this.vm.shortcuts.filter((item: PersonalizationShortcut) => item.active),
                  (item: PersonalizationShortcut) => { this.shortcutRow(item) }, (item: PersonalizationShortcut) => item.id + String(item.active))
              }
              if (this.vm.shortcuts.some((item: PersonalizationShortcut) => !item.active)) {
                Text($r('app.string.personalization_screen_tab_shortcuts_inactive_shortcuts')).fontSize(14)
                  .fontWeight(FontWeight.Medium).width('100%').padding({ top: 8, left: 16, right: 16, bottom: 8 })
                ForEach(this.vm.shortcuts.filter((item: PersonalizationShortcut) => !item.active),
                  (item: PersonalizationShortcut) => { this.shortcutRow(item) }, (item: PersonalizationShortcut) => item.id + String(item.active))
              }
            }
          }.width('100%').padding({ top: 16, bottom: 16 }).alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).width('100%').align(Alignment.TopStart)
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; })
  }
}

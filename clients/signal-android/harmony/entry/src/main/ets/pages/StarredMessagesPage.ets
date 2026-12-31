import { StarredMessageItem, StarredMessagesPageViewModel } from './viewmodel/StarredMessagesPageViewModel';

interface StarredMessagesParams {
  thread_id?: string;
}

@Builder
export function StarredMessagesPageBuilder() {
  StarredMessagesPage();
}

@ComponentV2
export struct StarredMessagesPage {
  @Local private model: StarredMessagesPageViewModel = new StarredMessagesPageViewModel();
  @Local private selectedId: string = '';
  @Local private showMenu: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  private openMessage(item: StarredMessageItem): void {
    // TODO(data-layer): resolve thread recipient and message position before opening the conversation.
    // MainPage needs a conversation-selection interface; see the unit requests.
    // Navigation is deferred until the conversation host exposes its selection interface.
  }

  @Builder
  private unstarMenu() {
    Column() {
      Text($r('app.string.conversation_selection__menu_unstar'))
        .padding(16)
        .onClick(() => {
          this.model.unstar(this.selectedId);
          this.showMenu = false;
        })
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.symbol_arrow_start_24'))
            .width(48).height(48).padding(12)
            .fillColor($r('app.color.signal_colorOnSurface'))
            .accessibilityText($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
            .accessibilityDescription($r('app.string.DefaultTopAppBar__navigate_up_content_description'))
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.StarredMessagesActivity__starred_messages'))
            .fontSize(22).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.signal_colorOnSurface'))
        }.width('100%').height(64).alignItems(VerticalAlign.Center)
        Stack({ alignContent: Alignment.Center }) {
          if (this.model.state === 'loading') {
            LoadingProgress().width(48).height(48)
          } else if (this.model.state === 'empty') {
            Column() {
              Image($r('app.media.symbol_star_24')).width(48).height(48)
                .fillColor($r('app.color.signal_colorOnSurface')).opacity(0.5)
              Blank().height(16)
              Text($r('app.string.StarredMessagesFragment__no_starred_messages'))
                .fontSize(28).fontColor($r('app.color.signal_colorOnSurface'))
              Blank().height(8)
              Text($r('app.string.StarredMessagesFragment__tap_and_hold_on_a_message_to_star_it'))
                .fontSize(16).fontColor($r('app.color.signal_colorOnSurface')).opacity(0.7)
                .textAlign(TextAlign.Center)
            }.width('100%').alignItems(HorizontalAlign.Center)
          } else {
            List() {
              ForEach(this.model.messages, (item: StarredMessageItem) => {
                ListItem() {
                  Text(item.text).width('100%').padding(16)
                    .onClick(() => this.openMessage(item))
                    .gesture(LongPressGesture().onAction(() => {
                      this.selectedId = item.id;
                      this.showMenu = true;
                    }))
                    .bindContextMenu(this.showMenu, this.unstarMenu, { onDisappear: () => { this.showMenu = false; } })
                }
              }, (item: StarredMessageItem) => item.id + ':' + item.text)
            }.width('100%').height('100%').padding({ bottom: 24 })
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorSurface'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const params = context.pathInfo.param as StarredMessagesParams;
      this.model.load(params?.thread_id ?? '');
    })
  }
}

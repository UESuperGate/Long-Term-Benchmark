import { UnifiedSupportDetailRouteParams } from '../navigation/CommonRouteParams';
import { UnifiedSupportConversation, UnifiedSupportPageViewModel } from './viewmodel/UnifiedSupportPageViewModel'
import { ConversationStatusBadge } from './components/UnifiedSupportPage/ConversationStatusBadge'

@Builder
export function UnifiedSupportPageBuilder() { UnifiedSupportPage() }

@ComponentV2
export struct UnifiedSupportPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: UnifiedSupportPageViewModel = new UnifiedSupportPageViewModel()
  @Local private refreshing: boolean = false

  private newConversation(): void {
    const detailParams: UnifiedSupportDetailRouteParams = { id: 0, status: 'bot', isBot: true };
    this.pathStack.pushPathByName('UnifiedSupportDetailPage', detailParams);
  }

  private async onRefresh(): Promise<void> {
    this.refreshing = true;
    await this.vm.loadVisible();
    this.refreshing = false;
  }

  @Builder private conversationRow(item: UnifiedSupportConversation) {
    Column() {
      Row() {
        Column() {
          ConversationStatusBadge({ status: item.status, isBot: item.isBot })
          Row() {
            Text(item.title.length > 0 ? item.title : item.description).fontSize(16)
              .fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            Text(item.updatedLabel).fontSize(14).margin({ left: 8 })
          }.width('100%').margin({ top: 4 })
          if (item.title.length > 0 && item.description.length > 0) {
            Text(item.description).fontSize(14).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 4 })
          }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Image($r('app.media.ic_chevron_right_white_24dp')).width(24).height(24).margin({ left: 8 })
      }.width('100%').padding(16).onClick(() => {
        this.pathStack.pushPathByName('UnifiedSupportDetailPage', item)
      })
      Divider().opacity(0.5)
    }.width('100%')
  }

  @Builder private emptyView() {
    Column() {
      Text('💬').fontSize(57)
      Text($r('app.string.he_support_empty_conversations_title')).fontSize(22).fontWeight(FontWeight.Bold)
        .margin({ top: 32 })
      Text($r('app.string.he_support_empty_conversations_message')).fontSize(16).textAlign(TextAlign.Center)
        .margin({ top: 16 })
      Button($r('app.string.he_support_empty_conversations_button')).margin({ top: 48 })
        .onClick(() => this.newConversation())
    }.width('100%').height('100%').padding(32).justifyContent(FlexAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .onClick(() => this.pathStack.pop()).accessibilityText($r('app.string.back'))
            .accessibilityDescription($r('app.string.back'))
          Text($r('app.string.unified_support_conversations_title')).fontSize(22).layoutWeight(1)
            .margin({ left: 16 })
          Text('+').fontSize(28).onClick(() => this.newConversation())
            .accessibilityText($r('app.string.unified_support_new_conversation_content_description'))
            .accessibilityDescription($r('app.string.unified_support_new_conversation_content_description'))
        }.width('100%').height(64).padding({ left: 16, right: 16 })
        if (this.vm.state === 'forbidden') {
          Column() { Text($r('app.string.error_generic')).fontSize(22) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'loading' && this.vm.conversations.length === 0) {
          Column() { LoadingProgress().width(36).height(36) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'offline' && this.vm.conversations.length === 0) {
          Column() { Text($r('app.string.no_network_title')).fontSize(22) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'error' && this.vm.conversations.length === 0) {
          Column() {
            Image($r('app.media.img_jetpack_empty_state'))
            Text($r('app.string.error_generic')).fontSize(22)
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.conversations.length === 0 && this.vm.state === 'loaded') {
          Column() { this.emptyView() }.width('100%').layoutWeight(1)
        } else {
          Refresh({ refreshing: $$this.refreshing }) {
            List() {
              ForEach(this.vm.conversations, (item: UnifiedSupportConversation) => {
                ListItem() { this.conversationRow(item) }
              }, (item: UnifiedSupportConversation) =>
                `${item.id}:${item.status}:${item.title}:${item.description}:${item.updatedLabel}:${item.isBot}`)
            }.width('100%').layoutWeight(1)
          }.onRefreshing(() => { void this.onRefresh(); }).width('100%').layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        void this.vm.init();
      })
      .onShown(() => { void this.vm.onForeground(); })
      .onHidden(() => { this.vm.dispose(); })
  }
}
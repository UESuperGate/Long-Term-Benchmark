@Builder
export function ConversationPopupPageBuilder() {
  ConversationPopupPage()
}

@ComponentV2
export struct ConversationPopupPage {
  build() {
    NavDestination() {
      // The Android non-bubble path immediately returns to the main activity.
    }
    .hideTitleBar(true)
    .backgroundColor(Color.Transparent)
    .onReady((context: NavDestinationContext) => {
      // TODO(data-layer): forward the conversation intent to the root host.
      context.pathStack.clear()
    })
  }
}

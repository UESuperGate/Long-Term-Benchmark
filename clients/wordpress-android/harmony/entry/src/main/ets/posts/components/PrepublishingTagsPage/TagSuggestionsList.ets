// PrepublishingTagsScreen.kt — TagSuggestionsList (LazyColumn max 320dp)
@ComponentV2
export struct TagSuggestionsList {
  @Param suggestions: string[] = [];
  @Event onSuggestionClick: (suggestion: string) => void = () => {};

  build() {
    List() {
      ForEach(this.suggestions, (suggestion: string) => {
        ListItem() {
          Text(suggestion)
            .width('100%')
            .fontSize(16)
            .lineHeight(24)
            .fontColor($r('app.color.chucker_color_on_surface'))
            .opacity(0.87)
            .padding({
              left: $r('app.float.margin_small'),
              right: $r('app.float.margin_small'),
              top: $r('app.float.margin_large'),
              bottom: $r('app.float.margin_large')
            })
            .onClick(() => {
              this.onSuggestionClick(suggestion);
            })
        }
      }, (suggestion: string) => suggestion)
    }
    .width('100%')
    .constraintSize({ maxHeight: 320 })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
  }
}
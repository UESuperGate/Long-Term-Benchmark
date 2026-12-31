export interface PagesListItem {
  id: string;
  title: string;
  subtitle: string;
  kind: string; // page, parent, topLevel, divider, empty
  selected: boolean;
}

@ComponentV2
export struct PagesListFragment {
  @Param selectedTab: number = 0;
  @Param searching: boolean = false;
  @Event onCreate: () => void = () => {};
  @Param items: PagesListItem[] = [];
  @Param parentSelection: boolean = false;
  @Event onItem: (item: PagesListItem) => void = () => {};
  @Event onMenu: (item: PagesListItem) => void = () => {};

  build() {
    Column() {
      if (this.items.length > 0) {
        List() {
          ForEach(this.items, (item: PagesListItem) => {
            ListItem() {
              if (item.kind === 'divider') {
                Text(item.title).width('100%')
              } else if (item.kind === 'empty') {
                Text(item.title).width('100%')
              } else {
                Row() {
                  Column() {
                    Text(item.title)
                    if (item.subtitle.length > 0) { Text(item.subtitle) }
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  if (this.parentSelection && item.selected) { Text('✓') }
                  if (!this.parentSelection) {
                    Button('⋮').onClick(() => this.onMenu(item))
                  }
                }.width('100%').onClick(() => this.onItem(item))
              }
            }
          }, (item: PagesListItem) => `${item.id}:${item.kind}:${item.title}:${item.subtitle}:${item.selected}`)
        }.width('100%').height('100%')
      } else if (this.searching) {
        Text($r('app.string.pages_empty_search_result'))
      } else if (this.selectedTab === 0) {
        Text($r('app.string.pages_empty_published'))
        Text($r('app.string.pages_empty_published_subtitle'))
        Button($r('app.string.pages_empty_list_button')).onClick(() => this.onCreate())
      } else if (this.selectedTab === 1) {
        Text($r('app.string.pages_empty_drafts'))
      } else if (this.selectedTab === 2) {
        Text($r('app.string.pages_empty_scheduled'))
      } else {
        Text($r('app.string.pages_empty_trashed'))
      }
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center)
  }
}

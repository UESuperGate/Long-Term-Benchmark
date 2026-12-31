import { SelectCategoriesItem, SelectCategoriesPageViewModel } from './viewmodel/SelectCategoriesPageViewModel';

@Builder
export function SelectCategoriesPageBuilder() {
  SelectCategoriesPage()
}

@ComponentV2
export struct SelectCategoriesPage {
  @Local private vm: SelectCategoriesPageViewModel = new SelectCategoriesPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private finishSelection(): void {
    this.pathStack.pop({ keySelectedCategoryIds: this.vm.selected });
  }

  @Builder
  addCategoryDialog() {
    Column() {
      TextInput({ placeholder: $r('app.string.category_name'), text: this.vm.newName })
        .onChange((value: string) => { this.vm.newName = value; this.vm.nameError = false; })
      if (this.vm.nameError) {
        Text($r('app.string.cat_name_required'))
      }
      Text($r('app.string.category_parent')).margin({ top: 12 })
      Text($r('app.string.top_level_category_name')).onClick(() => { this.vm.parentId = 0; })
      ForEach(this.vm.items, (item: SelectCategoriesItem) => {
        Text(item.name).padding({ left: 16 * (item.level + 1), right: 16 })
          .onClick(() => { this.vm.parentId = item.id; })
      }, (item: SelectCategoriesItem) => `${item.id}-${item.name}-${item.level}`)
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.vm.showAdd = false; })
        Button($r('app.string.ok')).onClick(() => { this.vm.submit(); })
      }
    }.width('100%').padding({ left: 24, right: 24, top: 24 }).alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button($r('app.string.back')).onClick(() => { this.finishSelection(); })
          Text($r('app.string.select_categories')).layoutWeight(1)
          Button($r('app.string.add_new_category')).onClick(() => { this.vm.beginAdd(); })
        }.width('100%')
        // REFRESH-REENTRY: mock never sets refreshing true; the async fetch remains unconnected.
        Refresh({ refreshing: this.vm.refreshing }) {
          if (this.vm.items.length === 0) {
            Column() {
              Text(this.vm.online ? $r('app.string.empty_list_default') : $r('app.string.no_network_title'))
            }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          } else {
            List() {
              ForEach(this.vm.items, (item: SelectCategoriesItem) => {
                ListItem() {
                  Row() {
                    Text(item.name).layoutWeight(1)
                    Checkbox().select(this.vm.selected.includes(item.id)).onChange(() => { this.vm.toggle(item.id); })
                  }.width('100%').constraintSize({ minHeight: 48 })
                  .padding({ left: 16 * item.level, right: 16, top: 12, bottom: 12 })
                }
              }, (item: SelectCategoriesItem) => `${item.id}-${item.name}-${item.level}-${this.vm.selected.includes(item.id)}`)
            }.width('100%').height('100%')
          }
        }.layoutWeight(1).width('100%').onRefreshing(() => { this.vm.refresh(); })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .bindSheet(this.vm.showAdd, this.addCategoryDialog(), { showClose: false, backgroundColor: $r('app.color.design_default_color_surface'), onDisappear: () => { this.vm.showAdd = false; } })
    }.hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as Record<string, Object>;
      const siteLocalId = typeof params?.siteLocalId === 'number' ? params.siteLocalId as number : 0;
      const selected = Array.isArray(params?.selectedCategoryIds) ?
        params.selectedCategoryIds as number[] : [];
      this.vm.setContext(siteLocalId, selected);
      this.vm.loadFromStore();
    })
    .onBackPressed(() => { this.finishSelection(); return true; })
  }
}

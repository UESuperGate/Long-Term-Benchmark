import { CategoryDetailPageViewModel, CategoryDetailParams, CategoryParentOption } from './viewmodel/CategoryDetailPageViewModel';
import { SimpleListItem } from './components/CategoryDetailPage/SimpleListItem';

@Builder
export function CategoryDetailPageBuilder() { CategoryDetailPage() }

@ComponentV2
export struct CategoryDetailPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: CategoryDetailPageViewModel = new CategoryDetailPageViewModel();
  @Local showParents: boolean = false;

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column() {
          Row() {
            Text('‹').fontSize(30).onClick(() => this.pathStack.pop())
            Text(this.vm.edit ? $r('app.string.update_category') : $r('app.string.prepublishing_nudges_add_category_button'))
              .fontSize(20).margin({ left: 24 }).layoutWeight(1)
            if (this.vm.edit) {
              Text($r('app.string.delete_yes')).onClick(() => { this.vm.showDelete = true; })
            }
          }.height(56).width('100%').padding({ left: 16, right: 16 })
          Column() {
            TextInput({ text: this.vm.name, placeholder: $r('app.string.category_name') })
              .width('100%').onChange((value: string) => { this.vm.name = value; })
            Text($r('app.string.category_parent')).margin({ top: 8 }).fontSize(16)
            Row() {
              if (this.vm.selectedParent === 0) {
                Text($r('app.string.top_level_category_name')).layoutWeight(1)
              } else {
                ForEach(this.vm.parents.filter((parent: CategoryParentOption) => parent.categoryId === this.vm.selectedParent),
                  (parent: CategoryParentOption) => { Text(parent.name).layoutWeight(1) },
                  (parent: CategoryParentOption) => `${parent.categoryId}-${parent.name}`)
              }
              Text('⌄')
            }.width('100%').height(40).padding({ left: 4, right: 4 }).margin({ top: 8 })
              .onClick(() => { this.showParents = true; })
            Button(this.vm.edit ? $r('app.string.update_category') : $r('app.string.prepublishing_nudges_add_category_button'))
              .width('100%').margin({ top: 8 }).enabled(this.vm.canSubmit()).onClick(() => this.vm.submit())
            if (this.vm.error !== null) { Text(this.vm.error).margin({ top: 8 }) }
          }.width('100%').padding({ left: 16, right: 16, top: 16 }).alignItems(HorizontalAlign.Start)
          Blank()
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.showParents) {
          Column() {
            Text($r('app.string.top_level_category_name')).width('100%').height(40)
              .onClick(() => { this.vm.chooseParent(0); this.showParents = false; })
            ForEach(this.vm.parents, (parent: CategoryParentOption) => {
              SimpleListItem({ label: parent.name, onSelect: () => { this.vm.chooseParent(parent.categoryId); this.showParents = false; } })
            }, (parent: CategoryParentOption) => `${parent.categoryId}-${parent.name}-${parent.level}`)
            Button($r('app.string.cancel')).onClick(() => { this.showParents = false; })
          }.width('90%').padding(16).backgroundColor($r('app.color.white'))
        }
        if (this.vm.showDelete) {
          Column({ space: 16 }) {
            Text($r('app.string.dlg_confirm_delete_category', this.vm.originalName))
            Row() {
              Button($r('app.string.cancel')).onClick(() => { this.vm.showDelete = false; })
              Button($r('app.string.delete_yes')).onClick(() => this.vm.deleteCategory())
            }.width('100%').justifyContent(FlexAlign.End)
          }.width('90%').padding(24).backgroundColor($r('app.color.white'))
        }
        if (this.vm.submitting) { LoadingProgress().width(40).height(40) }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        this.vm.start(ctx.pathInfo.param as CategoryDetailParams);
      })
  }
}

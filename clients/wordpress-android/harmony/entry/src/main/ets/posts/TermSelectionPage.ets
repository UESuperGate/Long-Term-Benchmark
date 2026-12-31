import { SelectableTermItem, TermSelectionPageViewModel } from './viewmodel/TermSelectionPageViewModel';

interface TermSelectionParams {
  extra_is_categories?: boolean;
  extra_selected_ids?: number[];
  siteLocalId?: number;
}

interface ParentSelectOption {
  value: string;
}

@Builder
export function TermSelectionPageBuilder() {
  TermSelectionPage()
}

@ComponentV2
export struct TermSelectionPage {
  @Local private vm: TermSelectionPageViewModel = new TermSelectionPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private parentSelectOptions(): ParentSelectOption[] {
    const options: ParentSelectOption[] = [{ value: '—' }];
    for (let i = 0; i < this.vm.terms.length; i++) {
      const term = this.vm.terms[i];
      options.push({ value: term.name });
    }
    return options;
  }

  @Builder
  addDialog() {
    Column({ space: 8 }) {
      Text($r('app.string.post_rs_settings_add_term'))
      TextInput({ placeholder: $r('app.string.post_rs_settings_term_name_hint'), text: this.vm.name })
        .onChange((value: string) => { this.vm.name = value; })
      if (this.vm.isCategories) {
        Text($r('app.string.post_rs_settings_parent_category'))
        Select(this.parentSelectOptions())
          .onSelect((index: number) => { this.vm.parentId = index > 0 ? this.vm.terms[index - 1].id : 0; })
      }
      Row() {
        Button($r('app.string.cancel')).onClick(() => { this.vm.showAdd = false; })
        Button($r('app.string.ok')).enabled(this.vm.name.trim().length > 0).onClick(() => { this.vm.create(); })
      }
    }.padding(16)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row() {
            Button($r('app.string.back')).onClick(() => { this.pathStack.pop(); })
            Text(this.vm.isCategories ? $r('app.string.categories') : $r('app.string.post_settings_tags'))
              .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.vm.changed()) {
              Button($r('app.string.save')).onClick(() => {
                this.pathStack.pop({ resultSelectedIds: this.vm.selectedIds });
              })
            }
          }.width('100%')
          if (this.vm.loading || this.vm.creating) {
            Column() { LoadingProgress() }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
          } else if (this.vm.error) {
            Column() {
              Text($r('app.string.request_failed_message'))
              Button($r('app.string.retry')).onClick(() => { this.vm.error = false; })
            }.layoutWeight(1).width('100%').padding(32).justifyContent(FlexAlign.Center)
          } else {
            TextInput({ placeholder: $r('app.string.post_rs_settings_search_terms'), text: this.vm.query })
              .onChange((value: string) => { this.vm.search(value); }).margin({ left: 16, right: 16, top: 8, bottom: 8 })
            if (this.vm.searching) {
              Column() { LoadingProgress() }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
            } else if (this.vm.terms.length === 0 && this.vm.query.length > 0) {
              Column() { Text($r('app.string.post_rs_settings_search_no_results')) }
                .layoutWeight(1).width('100%').padding(32).justifyContent(FlexAlign.Center)
            } else {
              List() {
                ForEach(this.vm.terms, (term: SelectableTermItem) => {
                  ListItem() {
                    Row() {
                      Checkbox().select(this.vm.selectedIds.includes(term.id))
                        .onChange(() => { this.vm.toggle(term.id); })
                      Text(term.name).margin({ left: 8 })
                    }.width('100%').padding({ left: 16 + term.level * 24, right: 16 })
                  }
                }, (term: SelectableTermItem) => `${term.id}-${term.name}-${term.level}-${this.vm.selectedIds.includes(term.id)}`)
              }.layoutWeight(1).width('100%')
            }
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (!this.vm.loading && !this.vm.error) {
          Button($r('app.string.post_rs_settings_add_term')).margin(16).onClick(() => { this.vm.showAdd = true; })
        }
      }.width('100%').height('100%')
      .bindSheet(this.vm.showAdd, this.addDialog(), { showClose: false, onDisappear: () => { this.vm.showAdd = false; } })
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as TermSelectionParams;
      this.vm.initialize(params?.extra_is_categories ?? true, params?.extra_selected_ids ?? [],
        params?.siteLocalId ?? 0);
    })
  }
}

import { ParentOption } from '../../model/TermsCreatePage/ParentOption';

@ComponentV2
export struct TermDetailsCard {
  @Param name: string = '';
  @Param slug: string = '';
  @Param description: string = '';
  @Param parentId: number = 0;
  @Param availableParents: ParentOption[] = [];
  @Param showParentField: boolean = false;
  @Param showParent: boolean = false;
  @Event onNameChange: (value: string) => void = () => {};
  @Event onSlugChange: (value: string) => void = () => {};
  @Event onDescriptionChange: (value: string) => void = () => {};
  @Event onParentChange: (parentId: number) => void = () => {};

  @Builder
  parentPicker() {
    Row() {
      Text($r('app.string.term_parent_label')).width(90)
      Select(this.availableParents.map((p: ParentOption) => ({ value: p.name } as SelectOption)))
        .selected(this.selectedParentIndex())
        .onSelect((index: number) => {
          if (index === 0) {
            this.onParentChange(0);
          } else {
            this.onParentChange(this.availableParents[index - 1].id);
          }
        })
    }.width('100%')
  }

  private selectedParentIndex(): number {
    if (this.parentId === 0) {
      return 0;
    }
    for (let i = 0; i < this.availableParents.length; i++) {
      if (this.availableParents[i].id === this.parentId) {
        return i + 1;
      }
    }
    return 0;
  }

  build() {
    Column({ space: 12 }) {
      Row() {
        Text($r('app.string.term_name_label')).width(90)
        TextInput({ text: this.name }).layoutWeight(1)
          .onChange((value: string) => { this.onNameChange(value); })
      }.width('100%')
      Row() {
        Text($r('app.string.term_slug_label')).width(90)
        TextInput({ text: this.slug }).layoutWeight(1)
          .onChange((value: string) => { this.onSlugChange(value); })
      }.width('100%')
      Row() {
        Text($r('app.string.term_description_label')).width(90)
        TextArea({ text: this.description }).layoutWeight(1).height(96)
          .onChange((value: string) => { this.onDescriptionChange(value); })
      }.width('100%').alignItems(VerticalAlign.Top)
      if (this.showParentField || this.showParent) {
        Row() {
          Text($r('app.string.term_parent_label')).width(90)
          Select([{ value: 'None' } as SelectOption].concat(
            this.availableParents.map((p: ParentOption) => ({ value: p.name } as SelectOption))
          ))
            .selected(this.selectedParentIndex())
            .layoutWeight(1)
            .onSelect((index: number) => {
              if (index === 0) {
                this.onParentChange(0);
              } else {
                this.onParentChange(this.availableParents[index - 1].id);
              }
            })
        }.width('100%')
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor($r('app.color.design_default_color_surface'))
    .borderRadius(8)
  }
}
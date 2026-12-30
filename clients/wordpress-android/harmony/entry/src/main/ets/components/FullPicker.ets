import { FullContentItem } from '../core/FullContentPort';
import { FullTaxonomyTerm } from '../core/FullPosts';

@Component
export struct FullMediaChoicePicker {
  @Prop items: FullContentItem[] = [];
  @Prop multi: boolean = false;
  onPick: (item: FullContentItem) => void = (_item: FullContentItem): void => {};
  onConfirm: (items: FullContentItem[]) => void = (_items: FullContentItem[]): void => {};
  onCancel: () => void = (): void => {};
  @State private selectedIds: string[] = [];
  private choose(item: FullContentItem): void {
    if (!this.multi) { this.onPick(item); return; }
    this.selectedIds = this.selectedIds.includes(item.id) ? this.selectedIds.filter((id: string) => id !== item.id) : this.selectedIds.concat([item.id]);
  }
  build() {
    Column({ space: 8 }) {
      Text('Choose an image').fontSize(16).fontWeight(FontWeight.Bold)
      if (this.items.length === 0) Text('No images available for this site').fontSize(13).fontColor('#687781')
      ForEach(this.items, (item: FullContentItem) => {
        Row({ space: 8 }) {
          if (item.image) Image(item.image).width(42).height(42).objectFit(ImageFit.Cover)
          Text(item.title || item.id).fontSize(14).layoutWeight(1)
          if (this.multi) Text(this.selectedIds.includes(item.id) ? '✓' : '○').fontSize(20).fontColor('#006AA6')
        }.padding(8).backgroundColor('#FFFFFF').borderRadius(8).onClick(() => this.choose(item))
      }, (item: FullContentItem) => item.id)
      if (this.multi) Button('Insert ' + this.selectedIds.length + ' selected').enabled(this.selectedIds.length > 0).onClick(() => {
        this.onConfirm(this.items.filter((item: FullContentItem) => this.selectedIds.includes(item.id)));
      })
      Button('Cancel').type(ButtonType.Normal).backgroundColor('#E8F2F8').fontColor('#006AA6').onClick(() => this.onCancel())
    }.padding(12).backgroundColor('#F2F7FA').borderRadius(10).width('100%')
  }
}

@Component
export struct FullTermPicker {
  @Prop title: string = 'Choose terms';
  @Prop terms: FullTaxonomyTerm[] = [];
  @Prop selectedIds: string[] = [];
  @Prop allowCreate: boolean = false;
  onConfirm: (ids: string[]) => void = (_ids: string[]): void => {};
  onCancel: () => void = (): void => {};
  @State private working: string[] = [];
  @State private newName: string = '';
  aboutToAppear(): void { this.working = this.selectedIds.slice(); }
  private toggle(id: string): void { this.working = this.working.includes(id) ? this.working.filter((value: string) => value !== id) : this.working.concat([id]); }
  build() {
    Column({ space: 8 }) {
      Text(this.title).fontSize(17).fontWeight(FontWeight.Bold)
      if (this.terms.length === 0) Text('No site terms available yet').fontSize(12).fontColor('#687781')
      ForEach(this.terms, (term: FullTaxonomyTerm) => {
        Row() {
          Text(term.name).fontSize(14).layoutWeight(1)
          Text(this.working.includes(term.id) ? '✓' : '○').fontSize(20).fontColor('#006AA6')
        }.padding(8).backgroundColor('#FFFFFF').borderRadius(8).onClick(() => this.toggle(term.id))
      }, (term: FullTaxonomyTerm) => term.id)
      if (this.allowCreate) {
        TextInput({ text: this.newName, placeholder: 'New local term' }).onChange((value: string) => { this.newName = value; })
        Button('Add local term').onClick(() => { const name = this.newName.trim(); if (name && !this.working.includes(name)) this.working = this.working.concat([name]); this.newName = ''; })
      }
      Row({ space: 8 }) {
        Button('Cancel').type(ButtonType.Normal).backgroundColor('#E8F2F8').fontColor('#006AA6').onClick(() => this.onCancel())
        Button('Use selection').onClick(() => this.onConfirm(this.working))
      }
    }.padding(12).backgroundColor('#F2F7FA').borderRadius(10).width('100%')
  }
}

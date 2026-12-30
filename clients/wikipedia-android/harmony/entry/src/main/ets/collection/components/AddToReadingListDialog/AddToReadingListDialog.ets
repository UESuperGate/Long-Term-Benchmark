import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { ReadingListItemView } from '../../../configuration/components/ReadingListItemView/ReadingListItemView'
import { WikiReadingList } from '../../../configuration/components/ReadingListItemView/ReadingListItemViewModels'
import { WikiPageTitle } from '../../../configuration/components/ArticleCard/ArticleCardModels'
import { AddToReadingListDialogViewModel } from '../../viewmodel/AddToReadingListDialogViewModel'
import { KtDialog } from '../../../configuration/components/KtDialog/KtDialog'

@ComponentV2
export struct AddToReadingListDialog {
  @Param titles: WikiPageTitle[] = []
  @Param lists: WikiReadingList[] = []
  @Param showDefaultList: boolean = true
  @Param invokeSource: string = ''
  @Event onDismiss: () => void = () => {}
  @Event onCreateList: (title: string, description: string) => WikiReadingList = (title: string, description: string) => {
    // TODO(data-layer) The host should persist the list and return its Room-backed snapshot.
    const list = new WikiReadingList()
    list.id = Date.now()
    list.listTitle = title
    list.description = description
    return list
  }
  @Event onAdd: (list: WikiReadingList, titles: WikiPageTitle[]) => string[] = (list: WikiReadingList, titles: WikiPageTitle[]) => {
    // TODO(data-layer) The host should insert only pages absent from this reading list.
    return titles.map(t => t.displayText ?? t.text)
  }
  @Event onMessage: (message: ResourceStr, list?: WikiReadingList, canView?: boolean) => void = () => {}
  @Local vm: AddToReadingListDialogViewModel = new AddToReadingListDialogViewModel()

  aboutToAppear(): void {
    const name = this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.default_reading_list_name').id)
    this.vm.init(this.lists, this.showDefaultList, name)
  }

  private add(list: WikiReadingList): void {
    if (!this.vm.canAdd(list, this.titles)) {
      this.onMessage($r('app.string.reading_list_article_limit_message', list.listTitle, 5000))
      this.onDismiss()
      return
    }
    const added = this.onAdd(list, this.titles)
    this.onMessage(this.vm.completion(list, this.titles, added), list, true)
    this.onDismiss()
  }

  private create(): void {
    if (!this.vm.canCreate()) {
      this.onMessage($r('app.string.reading_lists_limit_message'))
      this.onDismiss()
    } else {
      this.vm.draft = ''
      this.vm.description = ''
      this.vm.creating = true
    }
  }

  private commitCreate(): void {
    if (!this.vm.valid()) return
    const list = this.onCreateList(this.vm.draft.trim(), this.vm.description.trim())
    this.vm.lists = [...this.vm.lists, list]
    this.vm.creating = false
    this.add(list)
  }

  @Builder
  private createDialog() {
    // HIT-TEST: covers-below: the create-list dialog and scrim intentionally block the sheet until dismissed.
    Stack({ alignContent: Alignment.Center }) {
      // HIT-TEST: covers-below: the modal scrim dismisses the create-list dialog on outside taps.
      Column().width('100%').height('100%').backgroundColor($r('app.color.black_30'))
        .onClick(() => { this.vm.creating = false })
      Row() {
        KtDialog({ primaryHint: $r('app.string.reading_list_name_hint'),
          secondaryHint: $r('app.string.reading_list_description_hint'), showSecondary: true,
          requireNonBlank: true, existingTitles: this.vm.lists.map((list: WikiReadingList) => list.listTitle),
          onConfirm: (title: string, description: string) => {
            this.vm.draft = title
            this.vm.description = description
            this.commitCreate()
          }, onCancel: () => { this.vm.creating = false },
          onDismiss: () => { this.vm.creating = false } })
      }.width('100%').padding({ left: 24, right: 24 })
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Text($r('app.string.reading_list_save_to'))
          .fontSize(16).fontColor(wikiTheme.primary).height(56).width('100%')
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        Divider().strokeWidth(0.5).color(wikiTheme.border)
        Scroll() {
          Column() {
            Row({ space: 16 }) {
              Image($r('app.media.ic_add_gray_white_24dp')).width(56).height(56).padding(10)
                .backgroundColor($r('app.color.gray200')).borderRadius(2)
                .supportSvg2(true).colorFilter(tintFilter($r('app.color.gray500')))
              Text($r('app.string.reading_list_create_new')).fontSize(16).fontColor(wikiTheme.primary)
            }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 }).onClick(() => this.create())
            ForEach(this.vm.visible(), (list: WikiReadingList) => {
              ReadingListItemView({ readingList: list, description: 'SUMMARY', longClickable: false,
                overflowViewVisibility: false, callback: { onClick: (chosen: WikiReadingList) => this.add(chosen) } })
            }, (list: WikiReadingList) => JSON.stringify(list))
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start).backgroundColor(wikiTheme.paper)
      if (this.vm.creating) {
        this.createDialog()
      }
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
  }
}

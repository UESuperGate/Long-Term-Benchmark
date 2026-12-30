import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { TalkTemplatesPageViewModel } from './viewmodel/TalkTemplatesPageViewModel'
import { TalkTemplateRecord, TalkTemplatesArgs, TalkTemplatesReplyResult } from './model/TalkTemplatesPage/TalkTemplateRecord'
import { TalkLocalStore } from './model/TalkLocalStore'
import { common } from '@kit.AbilityKit'

@Builder
export function TalkTemplatesPageBuilder() {
  TalkTemplatesPage()
}

@ComponentV2
export struct TalkTemplatesPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TalkTemplatesPageViewModel = new TalkTemplatesPageViewModel()
  @Local confirmDelete: boolean = false
  @Local showUndo: boolean = false
  @Local deletedCount: number = 0
  @Local dragStartIndex: number = -1
  @Local dragCurrentIndex: number = -1

  private resourceText(value: ResourceStr): string {
    return typeof value === 'string' ? value :
      this.getUIContext().getHostContext()!.resourceManager.getStringSync(value.id)
  }

  private exampleSubject(index: number): ResourceStr {
    switch (index) {
      case 1: return $r('app.string.patroller_saved_message_title_vandalism')
      case 2: return $r('app.string.patroller_saved_message_title_editing_tests')
      case 3: return $r('app.string.patroller_saved_message_title_npov')
      case 4: return $r('app.string.patroller_saved_message_title_auto_trans')
      case 5: return $r('app.string.patroller_saved_message_title_coi_rem')
      case 6: return $r('app.string.patroller_saved_message_title_final_warning')
      case 7: return $r('app.string.patroller_saved_message_title_copy_vio')
      case 8: return $r('app.string.patroller_saved_message_title_edit_summary_reminder')
      case 9: return $r('app.string.patroller_saved_message_title_do_not_censor')
      case 10: return $r('app.string.patroller_saved_message_title_art_imp')
      default: return ''
    }
  }

  private exampleMessage(index: number): ResourceStr {
    switch (index) {
      case 0: return $r('app.string.talk_warn_saved_messages_usage_instruction')
      case 1: return $r('app.string.patroller_saved_message_body_vandalism')
      case 2: return $r('app.string.patroller_saved_message_body_editing_tests')
      case 3: return $r('app.string.patroller_saved_message_body_npov')
      case 4: return $r('app.string.patroller_saved_message_body_auto_trans')
      case 5: return $r('app.string.patroller_saved_message_body_coi_rem')
      case 6: return $r('app.string.patroller_saved_message_body_final_warning')
      case 7: return $r('app.string.patroller_saved_message_body_copy_vio')
      case 8: return $r('app.string.patroller_saved_message_body_edit_summary')
      case 9: return $r('app.string.patroller_saved_message_body_do_not_censor')
      case 10: return $r('app.string.patroller_saved_message_body_art_imp')
      default: return ''
    }
  }

  private displaySubject(item: TalkTemplateRecord): ResourceStr {
    return item.exampleIndex >= 0 ? this.exampleSubject(item.exampleIndex) : item.subject
  }

  private displayMessage(item: TalkTemplateRecord): ResourceStr {
    return item.exampleIndex >= 0 ? this.exampleMessage(item.exampleIndex) : item.message
  }

  private openArticle(): void {
    this.pathStack.pushPathByName('PagePage', { pageTitle: this.vm.pageTitle,
      source: 'SOURCE_TALK_TOPIC', inNewTab: true } as RoutePayload)
  }

  private openReply(item?: TalkTemplateRecord): void {
    if (item && item.exampleIndex === 0) { return }
    const subject = item ? this.resourceText(this.displaySubject(item)) : ''
    const body = item ? this.resourceText(this.displayMessage(item)) : ''
    this.pathStack.pushPathByName('TalkReplyPage', {
      pageTitle: this.vm.pageTitle,
      fromDiff: true,
      invokeSource: 'DIFF_ACTIVITY',
      templateManagement: this.vm.templateManagement,
      fromRevisionId: this.vm.fromRevisionId,
      toRevisionId: this.vm.toRevisionId,
      selectedTemplateSubject: subject,
      selectedTemplateBody: body,
      exampleTemplate: item ? item.exampleIndex >= 0 : false
    } as RoutePayload, (info: PopInfo) => {
      const result = info.result as TalkTemplatesReplyResult | undefined
      if (!result) { return }
      if (result.resultCode === 'backFromTopic') { this.vm.loadTemplates(); return }
      if (result.resultCode === 'editSuccess' || result.resultCode === 'saveTemplate') {
        this.pathStack.pop({ newRevisionId: result.newRevisionId, subject: result.subject,
          body: result.body, templateSaved: result.resultCode === 'saveTemplate', pageTitle: this.vm.pageTitle })
        return
      }
      if (result.newRevisionId && result.newRevisionId > 0) {
        this.pathStack.pop({ newRevisionId: result.newRevisionId, subject: result.subject,
          body: result.body, templateSaved: result.templateSaved, pageTitle: this.vm.pageTitle })
        return
      }
      if (result.templateSaved) {
        this.vm.loadTemplates()
        this.getUIContext().getPromptAction().showToast({ message: item ?
          $r('app.string.talk_templates_edit_message_updated') : $r('app.string.talk_templates_new_message_saved') })
      } else {
        this.vm.loadTemplates()
      }
    })
  }

  private async deleteOne(item: TalkTemplateRecord): Promise<void> {
    if (!this.vm.selectedIds.includes(item.id)) { this.vm.toggleSelected(item) }
    try { this.deletedCount = await this.vm.deleteSelected() }
    catch (error) { this.vm.error = (error as Error).message; return }
    this.showUndo = this.deletedCount > 0
  }

  private async deleteSelected(): Promise<void> {
    this.confirmDelete = false
    try { this.deletedCount = await this.vm.deleteSelected() }
    catch (error) { this.vm.error = (error as Error).message; return }
    this.showUndo = this.deletedCount > 0
  }

  private rowClicked(item: TalkTemplateRecord): void {
    if (item.exampleIndex === 0) { return }
    if (this.vm.editing) { this.vm.toggleSelected(item) } else { this.openReply(item) }
  }

  private async dragMoved(index: number, offset: number): Promise<void> {
    if (this.dragStartIndex < 0) { return }
    const target = Math.max(0, Math.min(this.vm.userTemplates.length - 1,
      this.dragStartIndex + Math.trunc(offset / 76)))
    if (target !== this.dragCurrentIndex) {
      try { await this.vm.moveItem(this.dragCurrentIndex, target) }
      catch (error) { this.vm.error = (error as Error).message }
      this.dragCurrentIndex = target
    }
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => { if (this.vm.editing) { this.vm.endEditing() } else { this.pathStack.pop() } })
      if (this.vm.editing) {
        Text($r('app.string.multi_select_items_selected', this.vm.selectedIds.length))
          .layoutWeight(1).fontSize(20).fontColor(wikiTheme.primary)
        Image($r('app.media.ic_outline_library_add_check_24')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => this.vm.selectAll())
        Image($r('app.media.ic_deselect_all')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).onClick(() => this.vm.unselectAll())
        Image($r('app.media.ic_delete_white_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
          .onClick(() => { this.confirmDelete = this.vm.selectedIds.length > 0 })
      } else {
        Text(this.vm.templateManagement ? $r('app.string.talk_warn_saved_messages') :
          this.vm.pageTitle || $r('app.string.talk_no_subject'))
          .layoutWeight(1).fontSize(20).fontColor(wikiTheme.primary)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .onClick(() => this.openArticle())
        if (this.vm.tab === 0 && this.vm.userTemplates.length > 0) {
          Text($r('app.string.talk_templates_menu_edit_title')).fontSize(16)
            .fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
            .margin({ left: 16, right: 16 }).onClick(() => this.vm.beginEditing())
        }
      }
    }.height(56).width('100%').background(wikiTheme.paper,
      { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  private tabs() {
    Row() {
      Column() {
        Text($r('app.string.talk_templates_your_messages_tab_title')).fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.vm.tab === 0 ? wikiTheme.progressive : wikiTheme.inactive)
          .height(46).textAlign(TextAlign.Center)
        Blank().height(2).width('100%')
          .backgroundColor(this.vm.tab === 0 ? wikiTheme.progressive : wikiTheme.border)
      }.layoutWeight(1).onClick(() => this.vm.selectTab(0))
      Column() {
        Text($r('app.string.talk_templates_example_messages_tab_title')).fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.vm.tab === 1 ? wikiTheme.progressive : wikiTheme.inactive)
          .height(46).textAlign(TextAlign.Center)
        Blank().height(2).width('100%')
          .backgroundColor(this.vm.tab === 1 ? wikiTheme.progressive : wikiTheme.border)
      }.layoutWeight(1).onClick(() => this.vm.selectTab(1))
    }.width('100%').backgroundColor(wikiTheme.paper)
  }

  @Builder
  private templateRow(item: TalkTemplateRecord, index: number) {
    Row() {
      if (this.vm.editing) {
        Checkbox({ name: item.id.toString(), group: 'talkTemplates' })
          .select(this.vm.selectedIds.includes(item.id)).width(24).height(24)
          .margin({ left: 20 })
          .onChange(() => this.vm.toggleSelected(item))
      }
      Column() {
        if (item.exampleIndex !== 0) {
          Text(this.displaySubject(item)).fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.primary).maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        Text(this.displayMessage(item)).fontSize(14).fontColor(wikiTheme.secondary)
          .maxLines(item.exampleIndex === 0 ? 6 : 1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontStyle(item.exampleIndex === 0 ? FontStyle.Italic : FontStyle.Normal)
          .width('100%')
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        .padding({ left: 18, right: 18, top: 16, bottom: 16 })
      if (this.vm.editing) {
        Image($r('app.media.drag_icon')).width(56).height(56).padding(16).supportSvg2(true)
          .colorFilter(tintFilter(wikiTheme.inactive))
          .priorityGesture(PanGesture({ direction: PanDirection.Vertical })
            .onActionStart(() => { this.dragStartIndex = index; this.dragCurrentIndex = index })
            .onActionUpdate(async (event: GestureEvent) => await this.dragMoved(index, event.offsetY))
            .onActionEnd(() => { this.dragStartIndex = -1; this.dragCurrentIndex = -1 }))
      }
    }.width('100%').backgroundColor(this.vm.selectedIds.includes(item.id) ?
      wikiTheme.background : wikiTheme.paper)
      .onClick(() => this.rowClicked(item))
      .gesture(LongPressGesture().onAction(() => {
        if (this.vm.tab === 0) {
          if (!this.vm.editing) { this.vm.beginEditing() }
          if (!this.vm.selectedIds.includes(item.id)) { this.vm.toggleSelected(item) }
        }
      }))
  }

  @Builder
  private templateList() {
    List() {
      ForEach(this.vm.visibleItems(), (item: TalkTemplateRecord, index: number) => {
        ListItem() {
          this.templateRow(item, index)
        }.swipeAction({ end: () => {
          if (this.vm.tab === 0 && !this.vm.editing) {
            Text($r('app.string.talk_templates_edit_message_dialog_delete'))
              .fontColor($r('app.color.white')).padding(16)
              .backgroundColor(wikiTheme.progressive)
              .onClick(async () => await this.deleteOne(item))
          }
        } })
        .border({ width: { top: 1 }, color: wikiTheme.border })
      }, (item: TalkTemplateRecord) => item.id + ':' + item.subject + ':' + item.message + ':' +
        item.order + ':' + this.vm.selectedIds.includes(item.id))
    }.width('100%').height('100%').padding({ bottom: 64 })
  }

  @Builder
  private empty() {
    Column() {
      Image($r('app.media.ic_empty_state_illustration')).width(120).height(120).supportSvg2(true)
      HtmlText({ text: this.resourceText($r('app.string.talk_templates_empty_message')),
        style: { size: 16 }, color: wikiTheme.primary, textAlign: TextAlign.Center,
        linkInteractionListener: () => this.vm.selectTab(1) })
        .width('100%').margin({ top: 8, bottom: 8 })
    }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .padding({ left: 16, right: 16 }).hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  private deleteDialog() {
    Column() {
      Text($r('app.plural.talk_templates_message_delete_description',
        this.vm.selectedIds.length, this.vm.selectedIds.length))
        .fontSize(16).fontColor(wikiTheme.primary).margin({ bottom: 24 })
      Row({ space: 24 }) {
        Text($r('app.string.talk_templates_new_message_dialog_cancel'))
          .fontColor(wikiTheme.progressive).onClick(() => this.confirmDelete = false)
        Text($r('app.string.talk_templates_edit_message_dialog_delete'))
          .fontColor(wikiTheme.progressive).onClick(async () => await this.deleteSelected())
      }.width('100%').justifyContent(FlexAlign.End)
    }.padding(24).width('86%').alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper).borderRadius(4)
      .shadow({ radius: 12, color: wikiTheme.border, offsetX: 0, offsetY: 4 })
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        this.tabs()
        Stack({ alignContent: Alignment.TopStart }) {
          if (this.vm.loading) {
            LoadingProgress().width('100%').height('100%').color(wikiTheme.progressive)
          } else if (this.vm.error) {
            WikiErrorView({ errorType: 'generic', caught: this.vm.error,
              retryClickListener: () => this.vm.loadTemplates(), backClickListener: () => this.pathStack.pop() })
          } else if (this.vm.visibleItems().length === 0) {
            this.empty()
          } else {
            this.templateList()
          }
          Row() {
            Button() {
              Image($r('app.media.outline_edit_square_24')).width(24).height(24).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.paper))
            }.width(56).height(56).borderRadius(16).backgroundColor(wikiTheme.progressive)
              .onClick(() => this.openReply())
          }.width('100%').height('100%').justifyContent(FlexAlign.End).alignItems(VerticalAlign.Bottom)
            .padding(12).hitTestBehavior(HitTestMode.Transparent)
          if (this.showUndo) {
            Column() {
              Row() {
                Text($r('app.plural.talk_templates_message_deleted', this.deletedCount, this.deletedCount))
                  .fontSize(14).fontColor(wikiTheme.paper).layoutWeight(1)
                Text($r('app.string.reading_list_item_delete_undo')).fontSize(14)
                  .fontColor(wikiTheme.paper).onClick(async () => {
                    try { await this.vm.undoDeletion(); this.showUndo = false }
                    catch (error) { this.vm.error = (error as Error).message }
                  })
              }.width('100%').padding(16).alignItems(VerticalAlign.Center)
                .justifyContent(FlexAlign.Start).backgroundColor(wikiTheme.primary)
            }.width('100%').height('100%').justifyContent(FlexAlign.End)
              .hitTestBehavior(HitTestMode.Transparent)
          }
          // MODE-STUB-OK: Android keeps the normal list visible when its delete dialog is closed.
          if (this.confirmDelete) {
            Column() { this.deleteDialog() }.width('100%').height('100%')
              .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
              .backgroundColor(withAlphaOf(wikiTheme.primary, 0.4))
          } else {
            Blank().visibility(Visibility.None).hitTestBehavior(HitTestMode.None)
          }
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.setStore(new TalkLocalStore(this.getUIContext().getHostContext() as common.UIAbilityContext))
        this.vm.configure((ctx.pathInfo.param as TalkTemplatesArgs | undefined) || {})
      })
      .onBackPressed(() => {
        if (this.confirmDelete) { this.confirmDelete = false; return true }
        if (this.vm.editing) { this.vm.endEditing(); return true }
        return false
      })
  }
}

import { WikiReadingList, ReadingListCallbacks } from './ReadingListItemViewModels'
import { wikiTheme } from '../../WikiTheme'
import { tintFilter } from '../../IconTint'
import { HtmlText } from '../HtmlText/HtmlText'

@ComponentV2
export struct ReadingListItemView {
  @Require @Param readingList: WikiReadingList
  @Param description: string = 'SUMMARY'
  @Param selectMode: boolean = false
  @Param newImport: boolean = false
  @Param callback: ReadingListCallbacks | undefined = undefined
  @Event saveClickListener?: () => void
  @Param thumbnailVisible: boolean = true
  @Param titleTextAppearance: Font | undefined = undefined
  @Param searchQuery: string | undefined = undefined
  @Param overflowViewVisibility: boolean = true
  @Param mode: string | undefined = undefined

  @Param notifications: boolean = false
  @Param accountName: string = ''
  @Param longClickable: boolean = false
  @Param showTooltip: boolean = false
  @Event dismissTooltip?: () => void
  @Local menuOpen: boolean = false
  @Local extended: boolean = false

  private title(): string {
    return this.readingList.listTitle || this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.default_reading_list_name').id)
  }

  private isDefault(): boolean {
    return this.title() === this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.default_reading_list_name').id)
  }

  private match(): number {
    return this.searchQuery ? this.title().toLowerCase().indexOf(this.searchQuery.toLowerCase()) : -1
  }

  private stats(): Resource {
    const count = this.readingList.pages.length
    const mb = this.readingList.sizeBytes / 1000000
    const saved = this.readingList.offlineCount ?? 0
    if (this.description === 'DETAIL') {
      return mb > 0 ? $r('app.plural.format_reading_list_statistical_detail', count, saved, count, mb) :
        $r('app.plural.format_reading_list_statistical_detail_without_size', count, saved, count)
    }
    return mb > 0 ? $r('app.plural.format_reading_list_statistical_summary', count, count, mb) :
      $r('app.plural.format_reading_list_statistical_summary_without_size', count, count)
  }

  @Builder
  tile(index: number) {
    Image(this.readingList.pages.filter(p => !!p.thumbUrl)[index]?.thumbUrl ?? '')
      .width(35).height(35).backgroundColor(wikiTheme.background).objectFit(ImageFit.Cover)
  }

  @Builder
  artwork() {
    if (this.isDefault() && !this.readingList.pages.length) {
      Image($r('app.media.ic_bookmark_gray_24dp')).supportSvg2(true).colorFilter(tintFilter($r('app.color.gray500')))
        .width(72).height(72).padding(10).backgroundColor($r('app.color.gray200')).borderRadius(2)
    } else {
      Column({ space: 2 }) {
        Row({ space: 2 }) {
          this.tile(0)
          this.tile(1)
        }
        Row({ space: 2 }) {
          this.tile(2)
          this.tile(3)
        }
      }.borderRadius(2).clip(true)
    }
  }

  @Builder
  more() {
    Menu() {
      if (this.mode === 'RECOMMENDED') {
        MenuItem({ startIcon: $r('app.media.ic_baseline_tune_24'), content: $r('app.string.recommended_reading_list_page_overflow_customize') })
          .onClick(() => this.callback?.onCustomize?.())
        MenuItem({ startIcon: $r('app.media.ic_share'), content: $r('app.string.reading_list_page_share') })
          .onClick(() => this.callback?.onShare?.(this.readingList))
        MenuItem({ startIcon: $r('app.media.baseline_info_24'), content: $r('app.string.recommended_reading_list_page_overflow_about') })
          .onClick(() => this.callback?.onAbout?.())
      } else {
        if (!this.isDefault()) {
          MenuItem({ content: $r('app.string.reading_list_menu_rename') }).onClick(() => this.callback?.onRename?.(this.readingList))
        }
        MenuItem({ content: $r('app.string.reading_list_action_menu_save_all_for_offline') })
          .onClick(() => this.callback?.onSaveAllOffline?.(this.readingList))
        MenuItem({ content: $r('app.string.reading_list_action_menu_remove_all_from_offline') })
          .onClick(() => this.callback?.onRemoveAllOffline?.(this.readingList))
        MenuItem({ content: $r('app.string.reading_list_menu_export') }).onClick(() => this.callback?.onExport?.(this.readingList))
        if (this.extended) {
          MenuItem({ content: this.readingList.selected ? $r('app.string.reading_list_menu_unselect') : $r('app.string.reading_list_menu_select') })
            .onClick(() => this.callback?.onSelectList?.(this.readingList))
        }
        if (!this.isDefault()) {
          MenuItem({ content: $r('app.string.reading_list_menu_delete') }).onClick(() => this.callback?.onDelete?.(this.readingList))
        }
        if (this.extended) {
          MenuItem({ content: $r('app.string.reading_list_share_menu_label') }).onClick(() => this.callback?.onShare?.(this.readingList))
        }
      }
    }
  }

  @Builder
  actions() {
    Row({ space: 4 }) {
      if (this.mode === 'DEFAULT') {
        Image($r('app.media.ic_share')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(48).height(48).padding(12).accessibilityText($r('app.string.reading_list_share_menu_label')).accessibilityDescription($r('app.string.reading_list_share_menu_label'))
          .onClick(() => this.callback?.onShare?.(this.readingList))
          .bindPopup(this.showTooltip, { message: this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.reading_list_share_menu_tooltip').id),
            onStateChange: (event) => { if (!event.isVisible) this.dismissTooltip?.() } })
      } else if (this.mode === 'RECOMMENDED') {
        Image($r('app.media.ic_bookmark_border_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(48).height(48).padding(12).accessibilityText($r('app.string.menu_page_add_to_default_list')).accessibilityDescription($r('app.string.menu_page_add_to_default_list'))
          .onClick(() => this.callback?.onSaveToList?.(this.readingList))
        Image(this.notifications ? $r('app.media.ic_notifications_active') : $r('app.media.outline_notifications_off_24'))
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).width(48).height(48).padding(12)
          .accessibilityText($r('app.string.recommended_reading_list_settings_notifications_title')).accessibilityDescription($r('app.string.recommended_reading_list_settings_notifications_title'))
          .onClick(() => this.callback?.onNotification?.())
      }
      if (this.overflowViewVisibility) {
        Image($r('app.media.ic_more_vert_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .width(48).height(48).padding(12).rotate({ angle: 90 }).onClick(() => {
            this.extended = false
            this.menuOpen = true
          })
      }
    }.margin({ left: 4 })
  }

  build() {
    Row() {
      if (this.selectMode) {
        Checkbox().select(this.readingList.selected).width(24).height(24).margin({ left: 24, right: 8 })
          .onClick(() => this.callback?.onChecked?.(this.readingList))
      }
      Column() {
        Flex({ wrap: FlexWrap.Wrap }) {
          Text() {
            if (this.match() >= 0) {
              Span(this.title().slice(0, this.match()))
              Span(this.title().slice(this.match(), this.match() + (this.searchQuery?.length ?? 0))).fontWeight(FontWeight.Bold)
              Span(this.title().slice(this.match() + (this.searchQuery?.length ?? 0)))
            } else {
              Span(this.title())
            }
          }.fontSize(this.titleTextAppearance?.size ?? 16).fontWeight(this.titleTextAppearance?.weight ?? FontWeight.Bold)
            .fontColor(wikiTheme.primary).lineHeight(24).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.newImport) {
            Text($r('app.string.shareable_reading_lists_new_indicator')).fontSize(16).fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.green600')).margin({ left: 16, right: 16 })
          }
        }.padding({ left: 16, right: 16 })
        if (this.mode === 'RECOMMENDED') {
          Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
            Image($r('app.media.ic_w_transparent')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary)).width(24).height(24)
            if (this.accountName) {
              HtmlText({ text: this.getUIContext().getHostContext()!.resourceManager.getStringSync($r('app.string.recommended_reading_list_page_subtitle_made_for').id, '<b>' + this.accountName + '</b>'), color: wikiTheme.secondary })
            } else {
              Text($r('app.string.recommended_reading_list_page_logged_out_subtitle_made_for_you')).fontSize(14).fontColor(wikiTheme.secondary).margin({ left: 4 })
            }
            Text($r('app.plural.recommended_reading_list_page_subtitle_articles', this.readingList.pages.length, this.readingList.pages.length))
              .fontSize(14).fontColor(wikiTheme.secondary).margin({ left: 4 })
          }.padding({ left: 16, right: 16, top: 6 })
        } else if (this.mode !== 'PREVIEW') {
          Text(this.stats()).fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary).maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).padding({ left: 16, right: 16, top: 6 })
        }
        if (this.isDefault() || this.readingList.description) {
          Text(this.isDefault() ? $r('app.string.default_reading_list_description') : this.readingList.description)
            .fontSize(14).lineHeight(24).fontColor(wikiTheme.secondary).maxLines(this.description === 'DETAIL' ? 2147483647 : 3)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).padding({ left: 16, right: 16, top: 4 })
        }
        if (this.mode && this.mode !== 'PREVIEW') {
          this.actions()
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.mode === 'PREVIEW') {
        Row({ space: 8 }) {
          Image($r('app.media.ic_bookmark_border_white_24dp')).width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
          Text($r('app.string.reading_lists_preview_save_button')).fontColor(wikiTheme.progressive).fontSize(14)
        }.height(40).padding({ left: 12, right: 12 }).border({ width: 1, color: wikiTheme.border, radius: 4 })
          .onClick(() => this.saveClickListener?.())
      } else if (this.thumbnailVisible) {
        this.artwork()
      }
    }.width('100%').padding({ top: 20, bottom: 16, right: this.thumbnailVisible || this.mode === 'PREVIEW' ? 16 : 0 })
      .alignItems(VerticalAlign.Top).onClick(() => this.callback?.onClick?.(this.readingList))
      .gesture(LongPressGesture().onAction(() => {
        if (this.longClickable && !this.mode) {
          this.extended = true
          this.menuOpen = true
        }
      }))
      .bindMenu(this.menuOpen, this.more(), { onDisappear: () => { this.menuOpen = false } })
  }
}

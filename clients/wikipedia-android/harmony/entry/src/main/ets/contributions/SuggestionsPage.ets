import { RoutePayload } from '../launch/RoutePayload'
import { withAlphaOf } from '../configuration/ThemeColor'
import { common } from '@kit.AbilityKit'
import { MediaWikiService } from '../shared/MediaWikiService'
import { pasteboard } from '@kit.BasicServicesKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'
import { UserInformationDialog } from '../community/components/UserInformationDialog/UserInformationDialog'
import { UserTalkPopupHelperDialog } from '../community/components/UserTalkPopupHelperDialog/UserTalkPopupHelperDialog'
import { WatchlistExpiryDialog } from '../community/components/WatchlistExpiryDialog/WatchlistExpiryDialog'
import { WikiPageTitle } from '../configuration/components/ArticleCard/ArticleCardModels'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { Suggestion, SuggestionParams, SuggestionResult, PatrolDiffLine } from './model/SuggestionsPage/Suggestion'
import { SuggestionsPageViewModel } from './viewmodel/SuggestionsPageViewModel'

interface EditSummaryPayload { displayTitle: string; title: string; description: string; lang: string; extractHtml?: string }


interface SuggestionPopResult { templateSaved?: boolean }

@Builder
export function SuggestionsPageBuilder() {
  SuggestionsPage()
}

@ComponentV2
export struct SuggestionsPage {
  private pathStack: NavPathStack = new NavPathStack()
  private copiedTagCaption: boolean = false
  private pager: SwiperController = new SwiperController()
  private vm: SuggestionsPageViewModel = new SuggestionsPageViewModel()
  @Local wide: boolean = false
  @Local expanded: boolean = true
  @Local scaleFactor: number = 1
  @Local modal: string = ''
  @Local step: number = 0
  @Local notice: ResourceStr = ''
  @Local noticeAction: ResourceStr = ''
  private noticeClick: () => void = () => {}
  private timer: number = -1
  // STATE-UNREAD: step 5 binds shared overlays to this host state.
  @Local selectedUser: string = ''
  // STATE-UNREAD: step 5 binds shared overlays to this host state.
  @Local previewTitle: string = ''
  // STATE-UNREAD: step 5 binds shared overlays to this host state.
  @Local showLinkPreview: boolean = false
  // STATE-UNREAD: step 5 binds shared overlays to this host state.
  @Local showExpiry: boolean = false
  // STATE-UNREAD: step 5 binds shared overlays to this host state.
  @Local showUserInfo: boolean = false
  // STATE-UNREAD: step 5 binds shared overlays to this host state.
  @Local showUserThanks: boolean = false

  private current(): Suggestion {
    return this.vm.items[this.vm.index]
  }

  private stringOf(res: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(res)
  }

  private open(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {
      this.message(url)
    })
  }

  private help(): void {
    const english = this.vm.action === 'ADD_DESCRIPTION' && this.vm.languages[this.vm.from] === 'English' ||
      this.vm.action === 'TRANSLATE_DESCRIPTION' && this.vm.languages[this.vm.to] === 'English'
    this.open(this.stringOf(this.vm.tags() ? $r('app.string.suggested_edits_image_tags_help_url') :
      english ? $r('app.string.short_description_help_url_en') : $r('app.string.android_app_edit_help_url')))
  }

  private message(label: ResourceStr, action: ResourceStr = '', click: () => void = () => {}, feedback: boolean = false): void {
    clearTimeout(this.timer)
    this.notice = label
    this.noticeAction = action
    this.noticeClick = click
    this.timer = setTimeout(() => {
      this.notice = ''
      if (feedback && !this.modal && this.vm.feedback()) this.modal = 'survey'
    }, 4000)
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer)
    this.vm.dispose()
  }

  private back(): boolean {
    if (this.modal) {
      if (this.modal !== 'exit') this.modal = ''
      return true
    }
    if (this.step) {
      this.step = 0
      return true
    }
    if (this.vm.tags() && this.current().chosen.length && !this.current().published) {
      this.modal = 'exit'
      return true
    }
    return false
  }

  private edit(card: Suggestion): void {
    if (this.vm.tags()) {
      this.vm.publish(card, () => { this.pager.showNext() })
        .catch(() => this.message($r('app.string.error_network_error')))
      return
    }
    const title = this.vm.caption() ? 'File:' + card.filename :
      this.vm.translates() ? card.targetTitle : card.title
    if (!title) return
    const editArgs: RoutePayload = {
      title: title, intentAction: this.vm.action, invokeSource: 'SUGGESTED_EDITS',
      sourceSummary: { displayTitle: card.title, title: card.title, description: card.caption,
        lang: this.vm.codeAt(this.vm.from), extractHtml: card.extract } as EditSummaryPayload,
      targetSummary: { displayTitle: title, title: title, description: card.contribution || card.targetDescription,
        lang: this.vm.translates() ? this.vm.codeAt(this.vm.to) : this.vm.codeAt(this.vm.from) } as EditSummaryPayload
    }; this.pathStack.pushPathByName('DescriptionEditPage', editArgs, (info: PopInfo) => {
      const result = info.result as SuggestionResult
      const value = result?.extraSourceAddedContribution ?? result?.addedContribution
      if (result?.resultCode === 1) {
        if (value) card.contribution = value
        this.message(this.vm.saved())
        this.pager.showNext()
      }
    })
  }

  private async openTagSearch(): Promise<void> {
    let value = this.vm.search
    if (this.copiedTagCaption) {
      try {
        const copied = (await pasteboard.getSystemPasteboard().getData()).getPrimaryText()
        if (copied) value = copied
      } catch {}
      this.copiedTagCaption = false
    }
    this.vm.searchTags(value)
    this.modal = 'search'
  }

  private accept(card: Suggestion): void {
    if (Date.now() - this.vm.started < 5000) {
      this.message($r('app.string.image_recommendation_tooltip_warning'))
      return
    }
    const sectionArgs: RoutePayload = {
      title: card.title, wikiSite: this.vm.languageCode(), sectionId: 0, invokeSource: 'EDIT_ADD_IMAGE',
      imageTitle: 'File:' + card.filename, imageSource: card.source,
      imageSourceProjects: card.projects.join(',')
    }
    this.pathStack.pushPathByName('EditSectionPage', sectionArgs, (info: PopInfo) => {
      const result = info.result as SuggestionResult
      const revId = result?.extraRevId ?? result?.revId
      if (revId !== undefined) {
        this.message($r('app.string.edit_saved_successfully'), $r('app.string.edit_published_view'), () => {
          this.pathStack.pushPathByName('ArticleEditDetailsPage', { title: card.title, revId: revId } as RoutePayload)
        })
        this.pager.showNext()
        this.vm.submitRecommendation(card, true, [], revId).catch(() => {})
      }
    })
  }

  private preview(title: string): void {
    if (title.startsWith('File:')) {
      this.pathStack.pushPathByName('FilePagePage', { title: title } as RoutePayload)
    } else if (title.startsWith('Talk:') || title.startsWith('User talk:')) {
      this.pathStack.pushPathByName('TalkTopicsPage', { title: title, invokeSource: 'DIFF_ACTIVITY' } as RoutePayload)
    } else {
      this.previewTitle = title
      // OVERLAY: LinkPreviewDialog
      this.showLinkPreview = true
    }
  }

  private warn(card: Suggestion): void {
    const title = 'User talk:' + card.author
    const templatesArgs: RoutePayload = {
      title: title, fromRevisionId: card.previousRevisionId, toRevisionId: card.revisionId
    }
    this.pathStack.pushPathByName('TalkTemplatesPage', templatesArgs, (info: PopInfo) => {
      if (info.result) {
        const result = info.result as SuggestionPopResult
        this.message(result.templateSaved ? $r('app.string.talk_warn_submitted_and_saved') : $r('app.string.talk_warn_submitted'),
          $r('app.string.patroller_tasks_patrol_edit_snackbar_view'), () => this.preview(title))
      }
    })
  }

  private share(copy: boolean): void {
    const card = this.current()
    const site = this.vm.languageCode()
    const url = `https://${site}.wikipedia.org/w/index.php?diff=${card.revisionId}` +
      (card.previousRevisionId ? `&oldid=${card.previousRevisionId}` : '') + `&variant=${site}`
    if (copy) {
      pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url))
        .then(() => this.message($r('app.string.address_copied'))).catch(() => this.message(url))
    } else {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      context.startAbility({ action: 'ohos.want.action.sendData', type: 'text/plain', parameters: { 'ability.params.stream': url } })
        .catch(() => this.message(url))
    }
  }

  @Builder
  glyph(icon: Resource, tint: ResourceColor) {
    Image(icon).supportSvg2(true).colorFilter(tintFilter(tint)).width(24).height(24)
  }

  @Builder
  menu() {
    Menu() {
      if (this.vm.patrol()) {
        MenuItem({ content: $r('app.string.menu_option_share_edit'), startIcon: $r('app.media.ic_share') }).onClick(() => this.share(false))
        MenuItem({ content: $r('app.string.menu_option_copy_link_to_clipboard'), startIcon: $r('app.media.ic_content_copy_24') }).onClick(() => this.share(true))
        MenuItem({ content: $r('app.string.patroller_diff_menu_edit_history_title'), startIcon: $r('app.media.ic_icon_revision_history_apps') })
          .onClick(() => this.pathStack.pushPathByName('EditHistoryListPage', { title: this.current().title } as RoutePayload))
        MenuItem({ content: $r('app.string.talk_warn_saved_messages'), startIcon: $r('app.media.ic_manage_template') })
          .onClick(() => this.pathStack.pushPathByName('TalkTemplatesPage', { title: 'User talk:' + this.current().title, manage: true } as RoutePayload))
        MenuItem({ content: $r('app.string.patroller_tasks_overflow_report'), startIcon: $r('app.media.ic_report_flag') })
          .onClick(() => { this.modal = 'survey' })
      } else if (this.current().state === 'ready') {
        MenuItem({ content: $r('app.string.image_recommendation_tutorial'), startIcon: $r('app.media.ic_light_bulb') })
          .onClick(() => { this.expanded = true; this.step = 1 })
      }
      MenuItem({ content: $r('app.string.suggested_edits_learn_more'), startIcon: $r('app.media.ic_info_outline_black_24dp') }).onClick(() => this.help())
      if (this.vm.recs()) {
        MenuItem({ content: $r('app.string.suggested_edits_report_feature'), startIcon: $r('app.media.ic_report_flag') })
          .onClick(() => this.open('mailto:' + this.stringOf($r('app.string.support_email')) + '?subject=' +
            encodeURIComponent(this.stringOf($r('app.string.email_report_image_recommendations_subject'))) +
            '&body=' + encodeURIComponent(this.stringOf($r('app.string.email_report_image_recommendations_body')))))
      }
    }
  }

  @Builder
  renderToolbar() {
    Row() {
      Row() { this.glyph($r('app.media.ic_arrow_back_black_24dp'), wikiTheme.primary) }
        .padding(12).onClick(() => { if (!this.back()) this.pathStack.pop() })
      Text(this.vm.title()).fontSize(20).fontWeight(FontWeight.Medium).fontColor(wikiTheme.primary)
        .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ left: 16 })
      if (this.vm.patrol() || this.vm.recs()) {
        Row() { this.glyph($r('app.media.ic_more_vert_white_24dp'), wikiTheme.primary) }.padding(12).bindMenu(this.menu())
      } else {
        Row() { this.glyph($r('app.media.ic_info_outline_black_24dp'), wikiTheme.progressive) }.padding(12).onClick(() => this.help())
      }
    }.height(56).width('100%').backgroundColor(wikiTheme.paper)
    if (this.vm.translates() && this.vm.languages.length > 1) {
      Row() {
        Select(this.vm.languages.map((lang: string): SelectOption => ({ value: lang })))
          .selected(this.vm.from).value(this.vm.languages[this.vm.from]).fontColor(wikiTheme.progressive)
          .backgroundColor(wikiTheme.paper).onSelect((i: number) => this.vm.language(true, i))
        Blank()
        Row() { this.glyph($r('app.media.ic_baseline_arrow_right_alt_24px'), wikiTheme.secondary) }
          .onClick(() => this.vm.language(true, this.vm.to))
        Blank()
        Select(this.vm.languages.map((lang: string): SelectOption => ({ value: lang })))
          .selected(this.vm.to).value(this.vm.languages[this.vm.to]).fontColor(wikiTheme.progressive)
          .backgroundColor(wikiTheme.paper).onSelect((i: number) => this.vm.language(false, i))
      }.height(48).width('100%').backgroundColor(wikiTheme.paper).shadow({ radius: 4 })
    }
  }

  @Builder
  arrow(previous: boolean, active: () => boolean, action: () => void) {
    Image($r('app.media.ic_chevron_forward_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
      .width(48).height(48).padding(12).scale({ x: previous ? -1 : 1 }).opacity(active() ? 1 : 0.31)
      .enabled(active()).onClick(action)
  }

  private canEdit(): boolean {
    const card = this.current()
    return card.state === 'ready' && (!this.vm.tags() || (!!card.chosen.length && !card.published))
  }

  @Builder
  controls() {
    Flex({ direction: this.wide ? FlexDirection.Column : FlexDirection.Row, alignItems: ItemAlign.Center,
      justifyContent: this.wide ? FlexAlign.Center : FlexAlign.SpaceBetween }) {
      this.arrow(true, () => this.vm.index > 0, () => { this.pager.showPrevious() })
      Button({ type: ButtonType.Capsule }) {
        Row({ space: 8 }) {
          if (!this.vm.tags() || this.wide) {
            Image(this.vm.tags() ? $r('app.media.ic_check_black_24dp') :
              this.current().contribution ? $r('app.media.ic_mode_edit_white_24dp') : $r('app.media.ic_add_gray_white_24dp')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.paper)).width(24).height(24)
          }
          if (!this.wide) {
            Text(this.vm.button(!!this.current().contribution)).fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.paper)
          }
        }
      }.padding({ left: this.wide ? 12 : 16, right: this.wide ? 12 : 16 }).height(this.wide ? 48 : 40)
      .backgroundColor(wikiTheme.progressive).enabled(this.canEdit()).opacity(this.canEdit() ? 1 : 0.5).onClick(() => { this.edit(this.current()) })
      this.arrow(false, () => true, () => { this.pager.showNext() })
    }.width(this.wide ? 72 : '100%').height(this.wide ? '100%' : 68)
    .padding({ left: this.wide ? 8 : 24, right: this.wide ? 16 : 24 })
  }

  @Builder
  photo(card: Suggestion, size: Length) {
    Image(card.image).width('100%').height(size).objectFit(ImageFit.Contain).draggable(false)
      .accessibilityText(card.caption).accessibilityDescription(card.caption).scale({ x: this.scaleFactor, y: this.scaleFactor })
      .gesture(PinchGesture().onActionUpdate((event: GestureEvent) => { this.scaleFactor = Math.max(1, event.scale) })
        .onActionEnd(() => { this.scaleFactor = 1 }).onActionCancel(() => { this.scaleFactor = 1 }))
      .onClick(() => {
        if (!this.vm.recs() && this.vm.showZoomHint()) this.message($r('app.string.suggested_edits_image_zoom_tooltip'))
        else if (this.vm.tags() || this.vm.recs()) this.preview('File:' + card.filename)
      })
  }

  @Builder
  detail(label: Resource, value: string) {
    Row() {
      Text(label).width('35%').fontSize(14).fontColor(wikiTheme.secondary)
      Text(value).layoutWeight(1).fontSize(14).fontColor(wikiTheme.primary)
    }.width('100%').padding(8)
  }

  @Builder
  summary(card: Suggestion) {
    Scroll() {
      Column() {
        this.photo(card, 300)
        Column() {
          if (!this.vm.caption()) {
            Text(card.title).fontSize(24).fontColor(wikiTheme.primary).padding({ left: 16, right: 16 })
          }
          if (this.vm.caption() || this.vm.translates() || card.contribution) {
            Text(card.contribution || card.caption || $r('app.string.suggested_edits_no_description')).width('100%')
              .fontSize(16).fontColor(wikiTheme.primary).padding({ left: 13, top: 10, right: 16, bottom: 10 })
              .border({ width: { left: 4 }, color: $r('app.color.blue600') }).backgroundColor(wikiTheme.background).margin({ top: 5 })
          }
          if (this.vm.caption()) {
            Column() {
              this.detail($r('app.string.suggested_edits_image_caption_summary_title_image'), card.filename)
              // BUILDER-STATIC: immutable sample author
              this.detail($r('app.string.suggested_edits_image_caption_summary_title_author'), this.vm.authors[0])
              // BUILDER-STATIC: immutable sample date
              this.detail($r('app.string.suggested_edits_image_caption_summary_title_date'), this.vm.dates[0])
              this.detail($r('app.string.suggested_edits_image_caption_summary_title_source'), 'Wikimedia Commons')
              this.detail($r('app.string.suggested_edits_image_caption_summary_title_license'), 'CC BY-SA 4.0')
            }.padding({ left: 16, right: 16 })
          } else {
            Text(card.extract).fontSize(16).fontColor(wikiTheme.primary).lineHeight(24).padding({ left: 16, right: 16, top: 10 })
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ top: 11 }).onClick(() => this.edit(card))
      }.width('100%')
    }.align(Alignment.TopStart).width('100%').height('100%')
  }

  @Builder
  tags(card: Suggestion) {
    Column() {
      this.photo(card, '60%')
      if (card.caption) {
        Text(card.caption).fontColor(wikiTheme.placeholder).fontSize(14).textAlign(TextAlign.Center)
          .copyOption(CopyOptions.LocalDevice).padding(8).onCopy(() => { this.copiedTagCaption = true })
      }
      if (card.published || !card.chosen.length) {
        Text(card.published ? $r('app.string.suggested_edits_image_tags_published_list') : $r('app.string.suggested_edits_image_tags_choose'))
          .fontStyle(FontStyle.Italic).fontColor(wikiTheme.placeholder).fontSize(14)
      } else {
        HtmlText({ text: this.stringOf($r('app.string.suggested_edits_cc0_notice',
          this.stringOf($r('app.string.terms_of_use_url')), this.stringOf($r('app.string.cc_0_url')))), style: { size: 12 },
          color: wikiTheme.secondary, textAlign: TextAlign.Center, linkInteractionListener: (url: string) => this.open(url) })
      }
      Scroll() {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
          ForEach(card.published ? card.tags : ['', ...card.tags], (label: string) => {
            Row({ space: 2 }) {
              this.glyph(card.chosen.includes(label) ? $r('app.media.ic_chip_check_24px') : $r('app.media.ic_chip_add_24px'), wikiTheme.placeholder)
              Text(label || $r('app.string.suggested_edits_image_tags_add_tag')).fontColor(wikiTheme.primary).fontSize(14)
            }.height(32).borderRadius(16).padding({ left: 8, right: 12 }).margin(8)
            .backgroundColor(card.published ? withAlphaOf($r('app.color.green600'), 48 / 255) : wikiTheme.border)
            .border({ width: 1, radius: 16, color: card.published ? $r('app.color.green600') : wikiTheme.border })
            .enabled(!card.published).onClick(async () => {
              if (label) await this.vm.selectTag(card, label)
              else await this.openTagSearch()
            })
          }, (label: string) => label)
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).margin({ top: 12 })
    }.width('100%').height('100%').padding({ left: 16, right: 16 })
  }

  @Builder
  recChoice(label: Resource, action: () => void, icon?: Resource) {
    Row({ space: 4 }) {
      if (icon) { this.glyph(icon, wikiTheme.progressive) }
      Text(label).fontSize(14).fontWeight(FontWeight.Medium).fontColor(wikiTheme.progressive)
    }.height(40).padding({ left: 12, right: 12 }).borderRadius(20)
    .border({ color: wikiTheme.border, width: 1, radius: 20 }).onClick(action)
  }

  @Builder
  recommendation(card: Suggestion) {
    Column() {
      Scroll() {
        Column() {
          Text(card.title).fontSize(26).fontColor(wikiTheme.primary)
          Text(card.caption).fontSize(13).fontColor(wikiTheme.secondary).margin({ top: 8 })
          Divider().width(64).strokeWidth(0.5).color(wikiTheme.border).margin({ top: 16, bottom: 16 })
          Text(card.extract).fontColor(wikiTheme.primary).fontSize(16).lineHeight(24)
          Text($r('app.string.read_more_section')).fontColor(wikiTheme.progressive).height(48).margin({ top: 16 })
            .onClick(() => this.pathStack.pushPathByName('PagePage', { title: card.title, newTab: true } as RoutePayload))
        }.alignItems(HorizontalAlign.Start).padding(16).width('100%')
      }.align(Alignment.TopStart).layoutWeight(1)
      Column() {
        Row() { Blank().width(32).height(4).backgroundColor(wikiTheme.border).borderRadius(2) }
          .height(28).width('100%').justifyContent(FlexAlign.Center).onClick(() => { this.expanded = !this.expanded })
        Scroll() {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              this.glyph($r('app.media.ic_robot_24'), wikiTheme.secondary)
              Text($r('app.string.image_recommendation_task_instruction')).fontSize(16).fontColor(wikiTheme.primary)
                .layoutWeight(1).backgroundColor(wikiTheme.background).padding(10).borderRadius(12)
            }.width('100%').padding({ left: 12, right: 12 }).onClick(() => { this.expanded = !this.expanded })
            if (this.expanded) {
              Column() {
                Stack({ alignContent: Alignment.TopEnd }) {
                  this.photo(card, 180)
                  Row() { this.glyph($r('app.media.ic_crop_free_24'), wikiTheme.primary) }.margin(8)
                }.width('100%').backgroundColor(wikiTheme.background)
                Column({ space: 4 }) {
                  Text(card.filename).fontSize(16).fontColor(wikiTheme.progressive)
                  Text(card.caption).fontSize(14).fontColor(wikiTheme.secondary)
                  Text('Wikimedia Commons').fontSize(14).fontColor(wikiTheme.secondary)
                }.alignItems(HorizontalAlign.Start).width('100%').padding(12)
              }.border({ width: 0.5, color: wikiTheme.border }).borderRadius(12).clip(true)
              .margin({ left: 44, right: 16 }).onClick(() => this.preview('File:' + card.filename))
              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceEvenly }) {
                this.recChoice($r('app.string.image_recommendation_accept'), () => this.accept(card), $r('app.media.ic_check_black_24dp'))
                this.recChoice($r('app.string.image_recommendation_reject'), () => { this.vm.reasons = []; this.modal = 'reject' }, $r('app.media.ic_close_black_24dp'))
                this.recChoice($r('app.string.image_recommendation_notsure'), () => { this.pager.showNext() })
              }.width('100%').padding({ bottom: 8 })
            }
          }.width('100%')
        }.layoutWeight(1).align(Alignment.TopStart)
      }.width('100%').height(this.expanded ? '70%' : 120).backgroundColor(wikiTheme.paper)
      .borderRadius({ topLeft: 16, topRight: 16 }).shadow({ radius: 16 })
      .animation({ duration: 250 }).gesture(PanGesture({ direction: PanDirection.Vertical })
        .onActionEnd((event: GestureEvent) => { this.expanded = event.offsetY < 0 }))
    }.width('100%').height('100%')
  }

  @Builder
  userMenu(name: string, from: boolean) {
    Menu() {
      MenuItem({ content: $r('app.string.menu_option_view_user_profile'), startIcon: $r('app.media.ic_user_avatar') })
        .onClick(() => this.pathStack.pushPathByName('PagePage', { title: 'User:' + name, newTab: true } as RoutePayload))
      MenuItem({ content: $r('app.string.menu_option_view_user_talk'), startIcon: $r('app.media.ic_user_talk') }).onClick(() => this.preview('User talk:' + name))
      MenuItem({ content: $r('app.string.patroller_tasks_edits_list_card_overflow_user_information'), startIcon: $r('app.media.ic_user_information') })
        .onClick(() => {
          this.selectedUser = name
          // OVERLAY: UserInformationDialog
          this.showUserInfo = true
        })
      MenuItem({ content: $r('app.string.menu_option_view_user_contributions'), startIcon: $r('app.media.ic_icon_user_contributions_ooui') })
        .onClick(() => this.pathStack.pushPathByName('UserContribListPage', { userName: name } as RoutePayload))
      if (from && this.vm.loggedIn) {
        MenuItem({ content: $r('app.string.thank_label'), startIcon: $r('app.media.ic_heart_24') }).onClick(() => {
          this.selectedUser = name
          // OVERLAY: UserTalkPopupHelperDialog
          this.showUserThanks = true
        })
      }
    }
  }

  @Builder
  revision(card: Suggestion, from: boolean) {
    Column({ space: 4 }) {
      Text(from ? $r('app.string.revision_diff_from') : $r('app.string.revision_diff_to')).fontSize(16).fontColor(wikiTheme.primary)
      Text(from && !card.previousRevisionId ? $r('app.string.revision_initial_none') :
        from ? card.previousTimestamp : card.timestamp).fontSize(16).fontWeight(FontWeight.Bold)
        .fontColor(from && !card.previousRevisionId ? wikiTheme.placeholder : from ? wikiTheme.progressive : $r('app.color.orange500'))
      if (!from || card.previousRevisionId) {
        Row({ space: 4 }) {
          this.glyph($r('app.media.ic_user_avatar'), from ? wikiTheme.progressive : $r('app.color.orange500'))
          Text(from ? card.previousAuthor : card.author).fontColor(from ? wikiTheme.progressive : $r('app.color.orange500')).fontSize(14)
        }.padding(8).border({ width: 1, color: wikiTheme.border }).borderRadius(20)
        .bindMenu(this.userMenu(from ? card.previousAuthor : card.author, from))
        Text((from ? card.previousAuthor + ' · ' + card.previousTimestamp : card.author + ' · ' + card.timestamp))
          .fontSize(14).fontColor(wikiTheme.primary)
      }
    }.alignItems(HorizontalAlign.Start).padding({ left: 16, top: 8, right: 8, bottom: 8 }).layoutWeight(1)
  }

  @Builder
  tab(icon: Resource, label: Resource, action: () => void) {
    Column({ space: 8 }) {
      this.glyph(icon, wikiTheme.placeholder)
      Text(label).fontSize(12).fontColor(wikiTheme.placeholder)
    }.height(72).layoutWeight(1).padding({ top: 12 }).onClick(action)
  }

  @Builder
  undoMenu() {
    Menu() {
      MenuItem({ content: $r('app.string.edit_rollback'), startIcon: $r('app.media.ic_rollback_24') }).onClick(() => { this.modal = 'rollback' })
      MenuItem({ content: $r('app.string.edit_undo'), startIcon: $r('app.media.ic_undo_themed_24dp') }).onClick(() => { this.vm.text = ''; this.modal = 'undo' })
    }
  }

  @Builder
  patrol(card: Suggestion) {
    Column() {
      Scroll() {
        Column() {
          Row() {
            Text(card.title).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.progressive)
              .layoutWeight(1).onClick(() => this.preview(card.title))
            this.arrow(true, () => card.previousRevisionId > 0,
              () => { this.vm.shiftPatrol(card, true).catch(() => {}) })
            this.arrow(false, () => card.revisionId < card.latestRevisionId,
              () => { this.vm.shiftPatrol(card, false).catch(() => {}) })
          }.width('100%').padding({ left: 16, top: 12 })
          Divider().color(wikiTheme.border).strokeWidth(0.5)
          Row() {
            this.revision(card, true)
            Divider().vertical(true).height(120).color(wikiTheme.border).strokeWidth(0.5)
            this.revision(card, false)
          }.alignItems(VerticalAlign.Top).width('100%')
          Divider().color(wikiTheme.border).strokeWidth(0.5)
          Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center, justifyContent: FlexAlign.SpaceEvenly }) {
            if (card.damageScore >= 0) {
              this.recChoice($r('app.string.edit_damage', `${Math.trunc(card.damageScore * 100)}%`),
                () => this.open(this.stringOf($r('app.string.quality_and_intent_filters_url'))))
            }
            if (card.intentScore >= 0) {
              this.recChoice($r('app.string.edit_intent', `${Math.trunc(card.intentScore * 100)}%`),
                () => this.open(this.stringOf($r('app.string.quality_and_intent_filters_url'))))
            }
            Text((card.byteDifference > 0 ? '+' : '') + card.byteDifference).fontWeight(FontWeight.Bold)
              .fontColor(card.byteDifference < 0 ? $r('app.color.red700') : $r('app.color.green600')).height(48)
          }.width('100%')
          Divider().color(wikiTheme.border).strokeWidth(0.5)
          if (card.state === 'protected') {
            Image($r('app.media.ic_baseline_lock_24')).width(64).height(64).margin(16)
            Text($r('app.string.revision_diff_protected')).fontColor(wikiTheme.placeholder).padding(16)
          } else {
            Column({ space: 8 }) {
              ForEach(card.diffLines, (line: PatrolDiffLine) => {
                Text(line.text || ' ').fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
                  .backgroundColor(line.type === 1 || line.type === 5 ?
                    withAlphaOf($r('app.color.green600'), 48 / 255) :
                    line.type === 2 || line.type === 4 ? withAlphaOf($r('app.color.red700'), 48 / 255) : Color.Transparent)
                  .decoration({ type: line.type === 2 || line.type === 4 ? TextDecorationType.LineThrough : TextDecorationType.None })
                  .padding(8).width('100%')
              }, (line: PatrolDiffLine, index: number) => `${index}-${line.type}-${line.lineNumber}-${line.text}`)
            }.width('100%').padding(16)
          }
        }.width('100%')
      }.layoutWeight(1).align(Alignment.TopStart)
      Row() {
        if (this.vm.loggedIn && card.state !== 'protected') {
          this.tab(card.thanked ? $r('app.media.ic_heart_24') : $r('app.media.ic_heart_outline_24'), $r('app.string.thank_label'),
            () => { if (!card.thanked) {
              this.selectedUser = card.author
              this.showUserThanks = true
            } })
        }
        if (this.vm.loggedIn) {
          this.tab(card.watched ? $r('app.media.ic_star_24') : $r('app.media.ic_baseline_star_outline_24'),
            card.watched ? $r('app.string.menu_page_unwatch') : $r('app.string.menu_page_watch'), () => {
              this.vm.watchPatrol(card, 'never', card.watched).then(() => {
                this.message(card.watched ? $r('app.string.menu_page_watched') : $r('app.string.menu_page_unwatch'),
                  card.watched ? $r('app.string.watchlist_page_add_to_watchlist_snackbar_action') : '', () => {
                    this.showExpiry = true
                  }, true)
              }).catch(() => this.message($r('app.string.error_network_error')))
            })
        }
        this.tab($r('app.media.ic_notification_user_talk'), $r('app.string.talk_title'), () => this.warn(card))
        if (this.vm.loggedIn && card.previousRevisionId > 0 && card.state !== 'protected') {
          if (this.vm.rollback && card.revisionId === card.latestRevisionId) {
            Column({ space: 8 }) {
              this.glyph($r('app.media.ic_undo_themed_24dp'), wikiTheme.placeholder)
              Text($r('app.string.edit_undo')).fontSize(12).fontColor(wikiTheme.placeholder)
            }.height(72).layoutWeight(1).padding({ top: 12 }).bindMenu(this.undoMenu())
          } else {
            this.tab($r('app.media.ic_undo_themed_24dp'), $r('app.string.edit_undo'), () => { this.vm.text = ''; this.modal = 'undo' })
          }
        }
      }.width('100%').backgroundColor(wikiTheme.paper)
    }.width('100%').height('100%')
  }

  @Builder
  header(label: Resource) {
    Text(label).fontSize(20).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary).width('100%')
  }

  @Builder
  actions(cancel: Resource, confirm: Resource, action: () => void, enabled: () => boolean = () => true) {
    Row({ space: 16 }) {
      Text(cancel).fontColor(wikiTheme.progressive).height(48).fontSize(14).onClick(() => { this.modal = '' })
      Text(confirm).fontColor(this.modal === 'undo' ? $r('app.color.red700') : wikiTheme.progressive).height(48).fontSize(14)
        .enabled(enabled()).opacity(enabled() ? 1 : 0.5).onClick(() => {
          this.modal = ''
          action()
        })
    }.width('100%').justifyContent(FlexAlign.End)
  }

  private surveyDone(): void {
    // TODO(data-layer) Submit survey response.
    this.modal = ''
    this.vm.feedback()
    this.message($r('app.string.survey_dialog_submitted_snackbar'))
  }

  @Builder
  dialog() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor(withAlphaOf($r('app.color.black'), 0.4))
        .onClick(() => { if (this.modal !== 'exit') this.modal = '' })
      Scroll() {
        Column({ space: 10 }) {
          if (this.modal === 'search') {
            TextInput({ text: this.vm.search, placeholder: $r('app.string.suggested_edits_image_tags_search') })
              .fontSize(14).defaultFocus(true).onChange((text: string) => { this.vm.searchTags(text) })
            if (this.vm.search && !this.vm.matches().length) {
              Text($r('app.string.search_no_results_found')).fontColor(wikiTheme.placeholder).fontStyle(FontStyle.Italic).height(48)
            }
            ForEach(this.vm.matches(), (label: string) => {
              Column({ space: 2 }) {
                Text(label).fontSize(16).fontColor(wikiTheme.primary)
                Text(this.current().caption).fontSize(12).fontColor(wikiTheme.secondary)
              }.width('100%').alignItems(HorizontalAlign.Start).padding(8).onClick(() => {
                if (!this.current().chosen.includes(label)) this.current().toggle(label)
                this.modal = ''
              })
            }, (label: string) => label)
          } else if (this.modal === 'exit') {
            this.header($r('app.string.talk_new_topic_exit_dialog_title'))
            Text($r('app.string.suggested_edits_image_tags_exit_dialog_message')).fontColor(wikiTheme.secondary)
            this.actions($r('app.string.edit_abandon_confirm_no'), $r('app.string.edit_abandon_confirm_yes'), () => { this.pathStack.pop() })
          } else if (this.modal === 'reject') {
            this.header($r('app.string.image_recommendation_reject_title'))
            Text($r('app.string.image_recommendation_reject_subtitle')).fontColor(wikiTheme.secondary).fontSize(16)
            ForEach(this.vm.rejectionLabels, (label: Resource, i: number) => {
              Divider().strokeWidth(0.5).color(wikiTheme.border)
              Row() {
                Checkbox().select(this.vm.reasons.includes(i)).selectedColor(wikiTheme.progressive).hitTestBehavior(HitTestMode.None)
                Text(label).layoutWeight(1).fontColor(wikiTheme.primary).fontSize(14)
              }.width('100%').onClick(() => this.vm.reason(i))
            }, (label: Resource) => label.id.toString())
            this.actions($r('app.string.survey_dialog_cancel'), $r('app.string.image_recommendation_reject_submit'), () => {
              const reasonCodes = ['notrelevant', 'noinfo', 'offensive', 'lowquality', 'unfamiliar', 'other']
              const chosen = this.vm.reasons.map((index: number) => reasonCodes[index])
              this.vm.submitRecommendation(this.current(), false, chosen).catch(() => {})
              this.pager.showNext()
            }, () => this.vm.reasons.length > 0)
          } else if (this.modal === 'rollback') {
            Text($r('app.string.revision_rollback_dialog_title')).fontColor(wikiTheme.primary).fontSize(16)
            this.actions($r('app.string.survey_dialog_cancel'), $r('app.string.reading_list_turned_sync_off_dialog_ok'), () => {
              this.vm.rollbackPatrol(this.current()).then(() => {
                this.message($r('app.string.patroller_tasks_patrol_edit_rollback_success'), '', () => {}, true)
                this.pager.showNext()
              }).catch(() => this.message($r('app.string.error_network_error')))
            })
          } else if (this.modal === 'undo') {
            this.header($r('app.string.revision_undo_title'))
            Text($r('app.string.revision_undo_message')).fontColor(wikiTheme.secondary).fontSize(16)
            TextArea({ placeholder: $r('app.string.revision_undo_summary_hint'), text: this.vm.text }).onChange((value: string) => { this.vm.text = value })
            Text($r('app.string.revision_undo_reason')).fontColor(wikiTheme.secondary).fontSize(12)
            this.actions($r('app.string.text_input_dialog_cancel_button_text'), $r('app.string.edit_undo'), () => {
              this.vm.undoPatrol(this.current(), this.vm.text).then(() => {
                this.message($r('app.string.patroller_tasks_patrol_edit_undo_success'), '', () => {}, true)
                this.pager.showNext()
              }).catch(() => this.message($r('app.string.error_network_error')))
            }, () => this.vm.text.trim().length > 0)
          } else if (this.modal === 'survey') {
            this.header($r('app.string.survey_dialog_title'))
            Text($r('app.string.survey_dialog_message')).fontColor(wikiTheme.secondary)
            ForEach([$r('app.string.survey_dialog_option_satisfied'), $r('app.string.survey_dialog_option_neutral'),
              $r('app.string.survey_dialog_option_unsatisfied')], (label: Resource, i: number) => {
              Row() {
                Radio({ value: i.toString(), group: 'survey' }).hitTestBehavior(HitTestMode.None)
                Text(label).fontColor(wikiTheme.primary).layoutWeight(1)
              }.width('100%').onClick(() => {
                if (!i) this.surveyDone()
                else { this.vm.text = ''; this.modal = 'feedback' }
              })
            }, (label: Resource) => label.id.toString())
            this.actions($r('app.string.survey_dialog_cancel'), $r('app.string.survey_dialog_submit'), () => { this.vm.text = ''; this.modal = 'feedback' })
          } else if (this.modal === 'feedback') {
            this.header($r('app.string.patroller_diff_feedback_dialog_feedback_title'))
            TextArea({ placeholder: $r('app.string.patroller_diff_feedback_dialog_input_hint'), text: this.vm.text })
              .onChange((value: string) => { this.vm.text = value })
            Text($r('app.string.survey_dialog_submit')).fontColor(wikiTheme.progressive).height(48).onClick(() => this.surveyDone())
          }
        }.padding(this.modal === 'thank' ? 0 : 24).alignItems(HorizontalAlign.Start).width('100%')
      }.align(Alignment.TopStart).width('88%').constraintSize({ maxHeight: '85%', maxWidth: 560 }).backgroundColor(wikiTheme.paper).borderRadius(16)
    }.width('100%').height('100%')
  }

  @Builder
  content(card: Suggestion) {
    Stack() {
      if (card.state === 'loading') {
        LoadingProgress().width(64).height(64).color(wikiTheme.progressive)
      } else if (card.state === 'error' || card.state === 'offline') {
        WikiErrorView({ errorType: card.state === 'offline' ? 'offline' : 'generic',
          retryForGenericError: !this.vm.patrol(), backClickListener: () => { this.pathStack.pop() },
          retryClickListener: () => this.vm.retryCard(card) })
      } else if (this.vm.recs() && card.state === 'empty') {
        Column({ space: 16 }) {
          Image($r('app.media.ic_hide_image_24')).width(72).height(72)
          HtmlText({ text: this.stringOf($r('app.string.image_recommendation_depleted')), color: wikiTheme.secondary,
            style: { size: 16 }, linkInteractionListener: () => { this.pathStack.pop() } })
        }.padding(16)
      } else if (this.vm.recs()) {
        this.recommendation(card)
      } else if (this.vm.tags()) {
        this.tags(card)
      } else if (this.vm.patrol()) {
        this.patrol(card)
      } else {
        this.summary(card)
      }
    }.width('100%').height('100%')
  }

  @Builder
  tips() {
    Column({ space: 8 }) {
      Text(this.vm.patrol() ? (this.step === 1 ? $r('app.string.patroller_diff_tooltip_one') : $r('app.string.patroller_diff_tooltip_two')) :
        (this.step === 1 ? $r('app.string.image_recommendation_tooltip_1') : this.step === 2 ?
          $r('app.string.image_recommendation_tooltip_2') : $r('app.string.image_recommendation_tooltip_3'))).fontColor(wikiTheme.paper).fontSize(14)
      Row() {
        Text(this.step + '/' + (this.vm.patrol() ? 2 : 3)).fontColor(wikiTheme.paper).fontSize(12)
        Blank()
        Text(this.step < (this.vm.patrol() ? 2 : 3) ? $r('app.string.image_recommendation_tooltip_next') : $r('app.string.temp_account_dialog_ok'))
          .fontColor(wikiTheme.paper).fontWeight(FontWeight.Bold).onClick(() => {
            const completed = this.step === (this.vm.patrol() ? 2 : 3)
            this.step = completed ? 0 : this.step + 1
            if (completed && this.vm.recs()) this.vm.completeRecIntro()
          })
      }.width('100%')
    }.alignItems(HorizontalAlign.Start).width('85%').backgroundColor(wikiTheme.progressive).borderRadius(12).padding(16)
    .margin({ bottom: this.step === 1 ? '55%' : this.step === 2 ? '32%' : '10%' })
  }

  @Builder
  sharedSheet() {
    if (this.showLinkPreview) {
      LinkPreviewDialog({ data: { title: this.previewTitle, pageUri: this.previewTitle, extractHtml: '' },
        state: 'content', onDismiss: () => { this.showLinkPreview = false },
        onOpenPage: (newTab: boolean) => this.pathStack.pushPathByName('PagePage',
          { title: this.previewTitle, newTab: newTab } as RoutePayload),
        onSaveArticle: () => this.pathStack.pushPathByName('PagePage', { title: this.previewTitle, action: 'save' } as RoutePayload) })
    } else if (this.showExpiry) {
      WatchlistExpiryDialog({ pageTitle: { wikiSite: this.vm.languageCode(), text: this.current().title },
        onWatch: (_pageTitle: WikiPageTitle, expiry: string) => this.vm.watchPatrol(this.current(), expiry),
        onExpiryChanged: () => { this.current().watched = true },
        onDismiss: () => { this.showExpiry = false },
        onMessage: (message: string) => this.message(message) })
    }
  }

  @Builder
  sharedUserDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%').backgroundColor(withAlphaOf($r('app.color.black'), 0.4))
        .onClick(() => { this.showUserInfo = false; this.showUserThanks = false })
      if (this.showUserInfo) {
        UserInformationDialog({ info: { username: this.selectedUser, editCount: 0, registrationDate: '' },
          state: 'loading', onDismiss: () => { this.showUserInfo = false } })
      } else if (this.showUserThanks) {
        UserTalkPopupHelperDialog({ pageTitle: { wikiSite: this.vm.languageCode(), text: this.selectedUser },
          revisionId: this.current().revisionId, pageId: this.current().pageId,
          onSendThanks: () => {
            this.current().thanked = true
            this.message($r('app.string.thank_success_message', this.selectedUser), '', () => {}, true)
          }, onDismiss: () => { this.showUserThanks = false } })
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        if (this.vm.items.length) {
          Column() {
            this.renderToolbar()
            Flex({ direction: this.wide ? FlexDirection.Row : FlexDirection.Column }) {
              Swiper(this.pager) {
                ForEach(this.vm.items, (card: Suggestion, i: number) => {
                  this.content(card)
                }, (card: Suggestion, i: number) =>
                  `${this.vm.from}-${this.vm.to}-${i}-${card.state}-${card.title}-${card.filename}-${card.caption}-${card.extract}` +
                  `-${card.chosen.join(',')}-${card.tags.join(',')}-${card.published}-${card.watched}-${card.thanked}` +
                  `-${card.revisionId}-${card.previousRevisionId}-${card.diffLines.length}`)
              }.index(this.vm.index).loop(false).indicator(false).disableSwipe(this.vm.recs()).cachedCount(2)
              .layoutWeight(1).onChange((i: number) => { this.vm.select(i); this.expanded = true })
              if (!this.vm.recs() && !this.vm.patrol()) {
                this.controls()
              }
            }.layoutWeight(1).width('100%')
          }.width('100%').height('100%')
          if (this.notice) {
            Row({ space: 12 }) {
              Text(this.notice).fontColor(wikiTheme.paper).fontSize(14).layoutWeight(1)
              if (this.noticeAction) {
                Text(this.noticeAction).fontWeight(FontWeight.Bold).fontColor(wikiTheme.paper).fontSize(14)
                  .onClick(() => { clearTimeout(this.timer); this.notice = ''; this.noticeClick() })
              }
            }.width('94%').padding(16).margin({ bottom: 72 }).borderRadius(8).backgroundColor(wikiTheme.primary)
          }
          if (this.step) { this.tips() }
          if (this.vm.publishing) {
            Column({ space: 12 }) {
              if (this.vm.publishing === 1) {
                LoadingProgress().color(wikiTheme.progressive).width(48).height(48)
              } else {
                Image($r('app.media.ic_check_borderless')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
                  .width(34).height(34).transition(TransitionEffect.OPACITY.animation({ duration: 500 }))
              }
              Text(this.vm.publishing === 1 ? $r('app.string.suggested_edits_image_tags_publishing') : $r('app.string.suggested_edits_image_tags_published'))
                .fontColor(wikiTheme.progressive)
            }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor(withAlphaOf(wikiTheme.paper, 0.9))
            .hitTestBehavior(HitTestMode.Block)
          }
          if (this.modal) { this.dialog() }
          if (this.showUserInfo || this.showUserThanks) { this.sharedUserDialog() }
        }
      }.width('100%').height('100%').onAreaChange((_old: Area, area: Area) => {
        this.wide = Number(area.width) > Number(area.height)
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper).onBackPressed(() => this.back())
    .bindSheet(this.showLinkPreview || this.showExpiry, this.sharedSheet(), {
      height: SheetSize.FIT_CONTENT, dragBar: true, showClose: false, backgroundColor: wikiTheme.paper,
      onDisappear: () => { this.showLinkPreview = false; this.showExpiry = false }
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      MediaWikiService.bindContext(this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.vm.onCardReady = () => {
        if (this.vm.shouldShowRecIntro() && !this.step && this.vm.index === 0) this.step = 1
        if (this.vm.showPatrolIntro()) this.step = 1
      }
      const intro = this.vm.initialize(ctx.pathInfo.param as SuggestionParams,
        this.getUIContext().getHostContext() as common.UIAbilityContext)
      if (intro) {
        this.pathStack.pushPathByName(intro, undefined, () => {
          this.vm.started = Date.now()
          this.current().startedAt = this.vm.started
          if (this.vm.recs() && this.current().state === 'ready') this.step = 1
        })
      } else if (this.vm.showPatrolIntro()) {
        this.step = 1
      }
    })
  }
}

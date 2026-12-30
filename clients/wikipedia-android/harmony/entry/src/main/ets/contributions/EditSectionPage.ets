import { RoutePayload } from '../launch/RoutePayload'
import { MediaWikiService } from '../shared/MediaWikiService'
import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { mainShell } from '../launch/MainShell'
import { tintFilter } from '../configuration/IconTint'
import { SyntaxHighlightViewAdapter } from '../configuration/components/SyntaxHighlightViewAdapter/SyntaxHighlightViewAdapter'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { CaptchaHandler } from '../configuration/components/CaptchaHandler/CaptchaHandler'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { EditSectionPageViewModel } from './viewmodel/EditSectionPageViewModel'
import { EditArgs, EditResult, EditSummary, LinkResult, MediaResult, TemplateResult } from './model/EditSectionPage/Section'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'
import { ReferenceDialog } from '../reader/components/ReferenceDialog/ReferenceDialog'
import { ThemeChooserDialog } from '../configuration/components/ThemeChooserDialog/ThemeChooserDialog'
import { defaultThemeChooserSettings, ThemeChooserSettings } from '../configuration/viewmodel/ThemeChooserDialogViewModel'
import { EditSectionActivityDialog } from './components/EditSectionActivityDialog/EditSectionActivityDialog'

@Builder
export function EditSectionPageBuilder() {
  EditSectionPage()
}

@ComponentV2
export struct EditSectionPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: EditSectionPageViewModel = new EditSectionPageViewModel()
  @Local keyboard: boolean = false
  @Local finding: boolean = false
  @Local themeChooser: boolean = false
  @Local linkPreview: boolean = false
  @Local reference: boolean = false
  @Local confirmExit: boolean = false

  private editingThemeSettings(): ThemeChooserSettings {
    const settings = defaultThemeChooserSettings()
    settings.editingTextSizeMultiplier = this.vm.prefs.sizeMultiplier
    settings.syntaxHighlight = this.vm.prefs.syntax
    settings.monospaceFont = this.vm.prefs.monospace
    settings.lineNumbers = this.vm.prefs.lineNumbers
    settings.typingSuggestions = this.vm.prefs.typingSuggestions
    return settings
  }

  @Builder
  private sharedSheet() {
    if (this.themeChooser) {
      ThemeChooserDialog({ isEditing: true, invokeSource: 'editSection',
        initialSettings: this.editingThemeSettings(),
        onSettingsChanged: (settings) => {
          this.vm.prefs.sizeMultiplier = settings.editingTextSizeMultiplier
          this.vm.prefs.syntax = settings.syntaxHighlight
          this.vm.prefs.monospace = settings.monospaceFont
          this.vm.prefs.lineNumbers = settings.lineNumbers
          this.vm.prefs.typingSuggestions = settings.typingSuggestions
        }, onDismiss: () => { this.themeChooser = false },
        onCancelThemeChooser: () => { this.themeChooser = false } })
    } else if (this.linkPreview) {
      LinkPreviewDialog({ data: { title: this.vm.target, pageUri: this.vm.target, extractHtml: '' },
        state: 'content', onDismiss: () => { this.linkPreview = false },
        onOpenPage: (newTab: boolean) => this.loadLink(this.vm.target, newTab) })
    } else if (this.reference) {
      ReferenceDialog({ references: [{ text: this.vm.target, html: '', href: this.vm.target }],
        onOpenLink: (url: string) => { this.reference = false; this.openPreviewLink(url) },
        onDismiss: () => { this.reference = false } })
    }
  }
  private editor: TextAreaController = new TextAreaController()
  private scroller: Scroller = new Scroller()
  private summaryInput: TextAreaController = new TextAreaController()
  private afterConfirm: () => void = () => { this.pathStack.pop() }

  private str(resource: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(resource.id)
  }

  private external(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const uri = url.startsWith('//') ? 'https:' + url : url
    if (/^https?:\/\//i.test(uri)) {
      context.openLink(uri).catch(() => { this.getUIContext().getPromptAction().showToast({ message: uri }) })
    }
  }

  private login(create: boolean): void {
    this.pathStack.pushPathByName('LoginPage', { login_request_source: 'edit', create_account_first: create } as RoutePayload,
      (info: PopInfo) => {
        if (info.result === true || info.result === 1 || mainShell.accountName.length) {
          this.vm.signedIn = true
          this.getUIContext().getPromptAction().showToast({ message: $r('app.string.login_success_toast') })
        }
      })
  }

  private accountText(footer: boolean): string {
    const help = this.str($r('app.string.temp_accounts_help_url'))
    if (mainShell.temporary) {
      return this.str(footer ? $r('app.string.temp_account_edit_status') : $r('app.string.temp_account_temp_dialog_body'))
        .replace('%1$s', mainShell.accountName).replace('%2$s', help)
    }
    if (this.vm.args.tempAccountsEnabled === false) {
      return this.str(footer ? $r('app.string.temp_account_anon_ip_edit_status') : $r('app.string.temp_account_anon_ip_dialog_body'))
    }
    return this.str(footer ? $r('app.string.temp_account_anon_edit_status') : $r('app.string.temp_account_anon_dialog_body'))
      .replace('%1$s', help)
  }

  private openPreviewLink(url: string): void {
    this.vm.target = url
    if (url.includes('#cite_')) {
      // OVERLAY: ReferenceDialog
      this.reference = true
    } else if (!url.startsWith('#') && !/\/wiki\/(File|Media):/i.test(url)) {
      this.vm.dialog = 'leave'
    }
  }

  private leave(): void {
    const url = this.vm.target
    const revision = url.match(/(?:diff=|Special:Diff\/)(\d+)/i)
    if (revision) {
      this.pathStack.pushPathByName('ArticleEditDetailsPage', { articleTitle: this.vm.args.title, revisionTo: Number(revision[1]) } as RoutePayload)
    } else if (/^(https?:)?\/\//i.test(url) && !url.includes('.wikipedia.org/wiki/')) {
      this.external(url)
    } else {
      this.pathStack.pushPathByName('PagePage', { title: url.replace(/^.*\/wiki\//, '').replace(/^\.\//, ''), inNewTab: false } as RoutePayload)
    }
  }

  private previewTitle(): void {
    const title = this.vm.link()
    if (title) {
      this.vm.target = title
      // OVERLAY: LinkPreviewDialog
      this.linkPreview = true
    }
  }

  private loadLink(title: string, inNewTab: boolean): void {
    this.linkPreview = false
    this.exit(() => { this.pathStack.pushPathByName('PagePage', { title: title, inNewTab: inNewTab } as RoutePayload) })
  }

  private exit(action: () => void): void {
    if (this.vm.modified) {
      this.afterConfirm = action
      // OVERLAY: EditSectionActivityDialog
      this.confirmExit = true
    } else {
      action()
    }
  }

  private back(): void {
    if (this.vm.busy) {
      return
    }
    if (this.vm.dialog) {
      this.vm.dismiss()
      return
    }
    if (this.finding) {
      this.finding = false
      return
    }
    this.vm.captcha = false
    this.vm.error = ''
    if (this.vm.stage === 2) {
      this.vm.stage = 1
    } else if (this.vm.stage === 1) {
      this.vm.stage = 0
      if (this.vm.addImage()) {
        this.vm.text = this.vm.original
        this.insertMedia()
      }
    } else {
      this.editor.stopEditing()
      this.exit(() => { this.pathStack.pop() })
    }
  }

  private next(): void {
    if (!this.vm.enabled()) {
      return
    }
    this.getUIContext().getFocusController().clearFocus()
    if (this.vm.stage === 0) {
      this.keyboard = false
      void this.vm.showPreview()
    } else if (this.vm.stage === 1) {
      this.getUIContext().animateTo({ duration: 200 }, () => { this.vm.stage = 2 })
    } else {
      void this.vm.save((result: EditResult) => { this.pathStack.pop(result) })
    }
  }

  private select(): void {
    const start = this.vm.start
    const end = this.vm.end
    setTimeout(() => {
      if (this.vm.stage === 0) {
        this.editor.setTextSelection(start, end, { menuPolicy: MenuPolicy.HIDE })
      }
    }, 0)
  }

  private insertMedia(): void {
    const args = this.vm.args
    const media = this.vm.media
    this.pathStack.pushPathByName('InsertMediaPage', {
      wikiSite: args.wikiSite, searchQuery: args.title, invokeSource: this.vm.addImage() ? 'EDIT_ADD_IMAGE' : 'EDIT_ACTIVITY',
      imageTitle: media.extraImageTitle ?? args.imageTitle, imageSource: args.imageSource,
      imageSourceProjects: args.imageSourceProjects, resultImageCaption: media.resultImageCaption,
      resultImageAlt: media.resultImageAlt, resultImageSize: media.resultImageSize, resultImageType: media.resultImageType,
      resultImagePos: media.resultImagePos
    } as RoutePayload, (info: PopInfo) => {
      const result = info.result as MediaResult
      if (result?.extraImageTitle) {
        this.vm.insertMedia(result)
        this.select()
      } else if (this.vm.addImage()) {
        this.pathStack.pop()
      }
    })
  }

  private insertLink(): void {
    if (this.vm.start !== this.vm.end) {
      this.vm.wrap('[[', ']]')
      this.select()
      return
    }
    this.pathStack.pushPathByName('SearchPage', { invokeSource: 'EDIT_ACTIVITY', returnLink: true } as RoutePayload, (info: PopInfo) => {
      const result = info.result as LinkResult
      if (result?.extraReturnLinkTitle) {
        this.vm.insert('[[' + result.extraReturnLinkTitle + ']]')
        this.select()
      }
    })
  }

  private template(): void {
    this.pathStack.pushPathByName('TemplatesSearchPage', {
      wikiSite: this.vm.args.wikiSite, invokeSource: 'EDIT_ACTIVITY', isFromDiff: false
    } as RoutePayload, (info: PopInfo) => {
      const result = info.result as TemplateResult
      if (result?.resultWikiText) {
        this.vm.insert(result.resultWikiText)
        this.select()
      }
    })
  }

  @Builder
  icon(image: Resource, action: () => void, color: ResourceColor = wikiTheme.placeholder) {
    Image(image).supportSvg2(true).colorFilter(tintFilter(color)).width(48).height(48).padding(12).onClick(action)
  }

  @Builder
  renderToolbar() {
    Row() {
      this.icon($r('app.media.ic_arrow_back_black_24dp'), () => { this.back() }, wikiTheme.primary)
      if (this.finding) {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.menu_page_find_in_page') })
          .backgroundColor(Color.Transparent).layoutWeight(1).fontColor(wikiTheme.primary)
          .id('sectionFind').onAppear(() => { this.getUIContext().getFocusController().requestFocus('sectionFind') })
          .onChange((v: string) => { this.vm.search(v); this.scrollMatch() })
        if (this.vm.query.length) {
          Text($r('app.string.find_in_page_result', this.vm.matches.length ? this.vm.index + 1 : 0, this.vm.matches.length))
            .fontSize(12).fontColor(this.vm.matches.length ? wikiTheme.secondary : $r('app.color.red700'))
        }
        Divider().vertical(true).height(38).margin({ left: 16 }).color(wikiTheme.border)
        this.arrow(-1)
        this.arrow(1)
      } else {
        Text(this.vm.stage === 0 ? '' : this.vm.stage === 1 ? $r('app.string.edit_preview') :
          $r('app.string.preview_edit_summarize_edit_title')).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor(wikiTheme.primary).layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (!this.vm.signedIn || mainShell.temporary) {
          this.icon(mainShell.temporary ? $r('app.media.ic_temp_account') : $r('app.media.ic_anon_account'),
            () => { this.vm.dialog = 'toolbar' })
        }
        if (this.vm.stage === 0) {
          if (this.vm.args.editNotices?.length) {
            Image($r('app.media.ic_warning_24')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
              .width(48).height(48).padding(12).onClick(() => { this.vm.tooltip = false; this.vm.dialog = 'notices' })
              .bindPopup(this.vm.tooltip, { message: this.str($r('app.string.edit_notices_tooltip')),
                placement: Placement.Bottom, onStateChange: (event) => { this.vm.tooltip = event.isVisible } })
          }
          this.icon($r('app.media.ic_find_in_page_24px'), () => {
            this.vm.search(this.vm.query)
            this.finding = true
            this.scrollMatch()
          })
          this.icon($r('app.media.ic_icon_format_size'), () => {
            // OVERLAY: ThemeChooserDialog
            this.themeChooser = true
          })
        }
        Text(this.vm.stage === 2 ? $r('app.string.edit_done') : this.vm.addImage() ?
          $r('app.string.onboarding_continue') : $r('app.string.edit_next')).padding({ left: 8, right: 8 })
          .fontSize(14).fontWeight(FontWeight.Medium).height(48).enabled(this.vm.enabled())
          .fontColor(this.vm.enabled() && (this.vm.stage !== 2 || this.vm.summary.length) ? wikiTheme.progressive : wikiTheme.placeholder)
          .onClick(() => { this.next() })
      }
    }.width('100%').height(64).backgroundColor(wikiTheme.paper).zIndex(1)
    .shadow({ radius: this.vm.stage === 0 ? 4 : 0, color: wikiTheme.border })
  }

  private scrollMatch(): void {
    const before = this.vm.text.slice(0, this.vm.matches[this.vm.index] ?? 0)
    this.scroller.scrollTo({ xOffset: 0, yOffset: Math.max(0, (before.split('\n').length - 1) * 24 - 32) })
  }

  @Builder
  arrow(by: number) {
    Image(by < 0 ? $r('app.media.ic_expand_less_white_24dp') : $r('app.media.ic_expand_more_white_24dp'))
      .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder)).width(48).height(48).padding(12)
      .enabled(this.vm.matches.length > 0).opacity(this.vm.matches.length ? 1 : 0.5)
      .gesture(GestureGroup(GestureMode.Exclusive,
        LongPressGesture().onAction(() => { this.vm.move(by, true); this.scrollMatch() }),
        TapGesture().onAction(() => { this.vm.move(by, false); this.scrollMatch() })))
  }

  @Builder
  formatButton(image: Resource, left: string, right: string) {
    this.icon(image, () => { this.vm.wrap(left, right); this.select() }, wikiTheme.primary)
  }

  @Builder
  formatting() {
    Scroll() {
      Row() {
        this.formatButton($r('app.media.ic_format_bold_black_24dp'), "'''", "'''")
        this.formatButton($r('app.media.ic_format_italic_black_24dp'), "''", "''")
        this.formatButton($r('app.media.ic_underlined_24'), '<u>', '</u>')
        this.formatButton($r('app.media.ic_strikethrough_24'), '<s>', '</s>')
        this.formatButton($r('app.media.ic_superscript_24'), '<sup>', '</sup>')
        this.formatButton($r('app.media.ic_subscript_24'), '<sub>', '</sub>')
        this.formatButton($r('app.media.ic_oojs_text_bigger'), '<big>', '</big>')
        this.formatButton($r('app.media.ic_oojs_text_smaller'), '<small>', '</small>')
        this.formatButton($r('app.media.ic_code_24'), '<code>', '</code>')
      }
    }.scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off).width('100%')
  }

  @Builder
  headings() {
    Row() {
      this.formatButton($r('app.media.ic_format_heading2_24'), '==', '==')
      this.formatButton($r('app.media.ic_format_heading3_24'), '===', '===')
      this.formatButton($r('app.media.ic_format_heading4_24'), '====', '====')
      this.formatButton($r('app.media.ic_format_heading5_24'), '=====', '=====')
    }
  }

  @Builder
  tools() {
    Scroll() {
      Row() {
        this.icon($r('app.media.ic_format_list_bulleted_black_24dp'), () => { this.vm.insert('\n* '); this.select() })
        this.icon($r('app.media.ic_format_list_numbered_black_24dp'), () => { this.vm.insert('\n# '); this.select() })
        this.icon($r('app.media.ic_undo_themed_24dp'), () => { this.vm.reverse(false); this.select() })
        this.icon($r('app.media.ic_redo_themed_24dp'), () => { this.vm.reverse(true); this.select() })
        this.icon($r('app.media.ic_visibility_24'), () => { this.previewTitle() })
        this.formatButton($r('app.media.ic_oojs_ui_icon_reference'), '<ref>', '</ref>')
      }
    }.layoutWeight(1).scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off)
  }

  private tokens(): string[] {
    if (this.finding && this.vm.query) {
      let start = 0
      const parts: string[] = []
      this.vm.matches.forEach((pos: number) => {
        parts.push(this.vm.text.slice(start, pos), this.vm.text.slice(pos, pos + this.vm.query.length))
        start = pos + this.vm.query.length
      })
      parts.push(this.vm.text.slice(start))
      return parts
    }
    return this.vm.text.split(/(\[\[.*?\]\]|\{\{.*?\}\}|<[^>]+>|'''?.+?'''+|==+.*?==+)/g)
  }

  @Builder
  highlight() {
    Text() {
      ForEach(this.tokens(), (part: string, i: number) => {
        if (i % 2 && this.finding && this.vm.query) {
          Span(part).fontColor(wikiTheme.primary).textBackgroundStyle({
            color: i === this.vm.index * 2 + 1 ? $r('app.color.yellow700') : wikiTheme.border
          })
        } else {
          Span(part).fontColor(i % 2 && this.vm.prefs.syntax ? wikiTheme.progressive : wikiTheme.primary)
        }
      }, (part: string, i: number) => [part, i, this.finding, this.vm.query, this.vm.index, this.vm.prefs.syntax].join(':'))
    }.width('100%').fontSize(16 * (1 + this.vm.prefs.sizeMultiplier * 0.1))
    .fontFamily(this.vm.prefs.monospace ? 'monospace' : 'sans-serif').lineHeight(24).hitTestBehavior(HitTestMode.None)
  }

  @Builder
  source() {
    Column() {
      Scroll(this.scroller) {
        Row() {
          if (this.vm.prefs.lineNumbers) {
            Text(this.vm.text.split('\n').map((line: string, i: number) => String(i + 1)).join('\n'))
              .width(32).fontSize(12.8).lineHeight(24).textAlign(TextAlign.End).padding({ right: 4 })
              .backgroundColor(wikiTheme.border).fontColor(wikiTheme.placeholder).margin({ right: 4 })
          }
          Stack({ alignContent: Alignment.TopStart }) {
            if (this.vm.prefs.syntax || this.finding) {
              this.highlight()
            }
            TextArea({ text: this.vm.text, controller: this.editor })
              .width('100%').padding(0).borderRadius(0).backgroundColor(Color.Transparent)
              .fontSize(16 * (1 + this.vm.prefs.sizeMultiplier * 0.1)).lineHeight(24)
              .fontFamily(this.vm.prefs.monospace ? 'monospace' : 'sans-serif')
              .fontColor(this.vm.prefs.syntax || this.finding ? Color.Transparent : wikiTheme.primary)
              .caretColor(wikiTheme.progressive).enabled(this.vm.allowed)
              .onTextSelectionChange((start: number, end: number) => { this.vm.start = start; this.vm.end = end })
              .onChange((v: string) => { this.vm.update(v) })
              .onClick(() => { this.finding = false; this.keyboard = true })
              .onEditChange((editing: boolean) => { this.keyboard = editing })
          }.layoutWeight(1)
        }.alignItems(VerticalAlign.Top).width('100%').padding({ left: this.vm.prefs.lineNumbers ? 0 : 12, right: 8, top: 8 })
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
      if (this.keyboard && !this.finding) {
        SyntaxHighlightViewAdapter({
          pageTitle: this.vm.args.title ?? '', editText: this.vm.text, invokeSource: 'EDIT_ACTIVITY',
          keyboard: () => { this.tools() }, formatting: () => { this.formatting() }, headings: () => { this.headings() },
          requestInsertMedia: () => { this.insertMedia() }, onRequestInsertTemplate: () => { this.template() },
          onRequestInsertLink: () => { this.insertLink() }, onPreviewLink: () => { this.previewTitle() }
        })
      }
    }.width('100%').height('100%')
  }

  @Builder
  preview() {
    Column() {
      Scroll() {
        HtmlText({ text: this.vm.preview, style: { size: 16 }, lineHeight: 24,
          linkInteractionListener: (url: string) => { this.openPreviewLink(url) } })
      }.align(Alignment.TopStart).layoutWeight(1).width('100%').padding(16)
      Divider().strokeWidth(0.5).color(wikiTheme.border)
      Row({ space: 8 }) {
        Image($r('app.media.ic_license_cc')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary)).width(24).height(24)
        Column() {
          HtmlText({ text: this.str($r('app.string.edit_save_action_license_logged_in'))
          .replace('%1$s', this.str($r('app.string.terms_of_use_url'))).replace('%2$s', this.str($r('app.string.cc_by_sa_4_url'))),
          color: wikiTheme.secondary, linkInteractionListener: (url: string) => { this.external(url) } })
        }.layoutWeight(1)
      }.width('100%').padding(16)
    }.width('100%').height('100%').backgroundColor(wikiTheme.paper)
  }

  @Builder
  checkbox(label: Resource, checked: boolean, enabled: boolean, update: (v: boolean) => void) {
    Row() {
      Checkbox().shape(CheckBoxShape.ROUNDED_SQUARE).select(checked).selectedColor(wikiTheme.progressive)
        .onChange(update)
      Text(label).fontColor(wikiTheme.primary).fontSize(16).layoutWeight(1).onClick(() => { update(!checked) })
    }.enabled(enabled).opacity(enabled ? 1 : 0.5).constraintSize({ minHeight: 48 }).layoutWeight(1)
  }

  @Builder
  chip(label: Resource) {
    Text(label).fontColor(wikiTheme.primary).fontSize(14).padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor(wikiTheme.background).border({ color: wikiTheme.border, width: 1, radius: 8 })
      .margin({ left: 4, right: 4 }).onClick(() => {
        this.vm.setSummary(this.str(label))
        setTimeout(() => { this.summaryInput.caretPosition(this.vm.summary.length) }, 0)
      })
  }

  @Builder
  summary() {
    Scroll() {
      Column() {
        Row() {
          TextArea({ text: this.vm.summary, controller: this.summaryInput, placeholder: $r('app.string.preview_edit_summarize_edit_hint') })
            .maxLength(255).maxLines(3).layoutWeight(1).fontColor(wikiTheme.primary).backgroundColor(Color.Transparent)
            .enterKeyType(EnterKeyType.Done).onSubmit(() => { this.next() }).id('sectionSummary')
            .onChange((v: string) => { this.vm.setSummary(v, true) })
            .onAppear(() => { this.getUIContext().getFocusController().requestFocus('sectionSummary') })
          this.icon($r('app.media.ic_mic_black_24dp'), () => {
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_voice_search_not_available') })
          })
        }.width('100%').constraintSize({ minHeight: 56 }).backgroundColor(wikiTheme.background)
        .border({ width: { bottom: 1 }, color: wikiTheme.progressive })
        ForEach(this.vm.suggestions, (entry: EditSummary) => {
          Text(entry.summary).fontSize(16).fontColor(wikiTheme.primary).padding(12).width('100%')
            .onClick(() => { this.vm.setSummary(entry.summary) })
        }, (entry: EditSummary) => entry.summary)
        Scroll() {
          Row() {
            if (this.vm.addImage()) {
              this.chip($r('app.string.edit_summary_added_image_and_caption'))
              this.chip($r('app.string.edit_summary_added_image'))
            } else {
              this.chip($r('app.string.edit_summary_tag_typo'))
              this.chip($r('app.string.edit_summary_tag_grammar'))
              this.chip($r('app.string.edit_summary_tag_links'))
            }
          }
        }.scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Off).width('100%').height(48)
        .margin({ top: 4 })
        Row() {
          this.checkbox($r('app.string.preview_edit_minor_edit'), this.vm.minor, true, (v: boolean) => { this.vm.minor = v })
          this.icon($r('app.media.ic_info_outline_black_24dp'), () => {
            this.external(this.str($r('app.string.meta_minor_edit_url')))
          }, wikiTheme.secondary)
        }.width('100%')
        Row() {
          this.checkbox($r('app.string.preview_edit_watch_this_page'), this.vm.watch, this.vm.signedIn,
            (v: boolean) => { this.vm.watch = v })
          this.icon($r('app.media.ic_info_outline_black_24dp'), () => {
            this.external(this.str($r('app.string.meta_watching_pages_url')))
          }, wikiTheme.secondary)
        }.width('100%')
        Row({ space: 6 }) {
          Image($r('app.media.ic_open_in_new_black_24px')).width(24).height(24).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.secondary))
          Text($r('app.string.preview_edit_learn_more')).fontColor(wikiTheme.primary).fontSize(14)
        }.height(48).width('100%').onClick(() => { this.external(this.str($r('app.string.meta_edit_summary_url'))) })
        if (!this.vm.signedIn || mainShell.temporary) {
          Divider().strokeWidth(0.5).color(wikiTheme.border)
          Row({ space: 12 }) {
            Image(mainShell.temporary ? $r('app.media.ic_temp_account') : $r('app.media.ic_anon_account'))
              .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
            Column() {
              HtmlText({ text: this.accountText(true), color: wikiTheme.secondary,
              linkInteractionListener: (url: string) => { this.external(url) } })
            }.layoutWeight(1)
          }.width('100%').margin({ top: 16, bottom: 16 })
        }
      }.width('100%').padding({ left: 16, right: 16, top: 8 }).alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart).backgroundColor(wikiTheme.paper)
    .transition(TransitionEffect.OPACITY)
  }

  @Builder
  notices() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Column() {
        Image($r('app.media.ic_warning_24')).width(64).height(64).supportSvg2(true)
          .colorFilter(tintFilter($r('app.color.yellow700'))).margin({ top: 8 })
        Text($r('app.string.edit_notices')).fontSize(24).fontWeight(FontWeight.Bold).fontColor(wikiTheme.primary)
        Text($r('app.string.edit_notices_please_read')).fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(wikiTheme.primary).textAlign(TextAlign.Center).margin({ bottom: 8 })
        Scroll() {
          Column() {
            Divider().color(wikiTheme.border)
            ForEach(this.vm.args.editNotices ?? [], (notice: string) => {
              HtmlText({ text: notice.replace(/<style[^>]*>[\s\S]*?<\/style>/gi, ''),
                linkInteractionListener: (url: string) => { this.external(url) } }).margin({ top: 16, bottom: 16 })
              Divider().color(wikiTheme.border)
            }, (notice: string, i: number) => i + notice)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.layoutWeight(1).align(Alignment.TopStart)
        Row() {
          this.checkbox($r('app.string.edit_notices_show_auto'), this.vm.autoNotices, true,
            (v: boolean) => { this.vm.changeNotices(v) })
        }.width('100%')
      }.width('100%').height('100%').padding({ left: 16, right: 16 })
      this.icon($r('app.media.ic_close_black_24dp'), () => { this.vm.dismiss() }, wikiTheme.secondary)
    }.height('90%').width('100%').backgroundColor(wikiTheme.paper).borderRadius(28)
  }

  @Builder
  dialogButton(label: Resource, action: () => void) {
    Text(label).fontSize(14).fontColor(wikiTheme.progressive).fontWeight(FontWeight.Medium)
      .padding(12).onClick(() => { this.vm.dismiss(); action() })
  }

  @Builder
  popup() {
    Stack() {
      Row().width('100%').height('100%').backgroundColor($r('app.color.black')).opacity(0.32)
        .onClick(() => { this.vm.dismiss() })
      Column() {
        if (this.vm.dialog === 'notices') {
          this.notices()
        } else {
          Column({ space: 16 }) {
            if (this.vm.dialog === 'account' || this.vm.dialog === 'toolbar') {
              Image(mainShell.temporary ? $r('app.media.ic_temp_account') : $r('app.media.ic_anon_account'))
                .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
              Text(mainShell.temporary ? $r('app.string.temp_account_using_title') : $r('app.string.temp_account_not_logged_in'))
                .fontColor(wikiTheme.primary).fontSize(20).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
              HtmlText({ text: this.accountText(false), color: wikiTheme.secondary, linkInteractionListener: (url: string) => {
                this.vm.dismiss()
                if (url.includes('#login') || url.includes('#createaccount')) {
                  this.login(url.includes('#createaccount'))
                } else {
                  this.external(url)
                }
              } })
              Row() {
                if (this.vm.dialog === 'toolbar') {
                  this.dialogButton($r('app.string.create_account_login'), () => { this.login(true) })
                  this.dialogButton($r('app.string.temp_account_dialog_ok'), () => {})
                } else {
                  this.dialogButton($r('app.string.temp_account_dialog_ok'), () => {})
                  this.dialogButton($r('app.string.create_account_button'), () => { this.login(true) })
                }
              }.width('100%').justifyContent(FlexAlign.End)
            } else if (this.vm.dialog === 'talk') {
              HtmlText({ text: this.str($r('app.string.talk_edit_disclaimer')),
                linkInteractionListener: (url: string) => { this.external(url) } })
              Row() {
                this.checkbox($r('app.string.reading_list_prompt_turned_sync_on_dialog_do_not_show'), this.vm.skipTalk, true,
                  (v: boolean) => { this.vm.skipTalk = v })
              }.width('100%')
              Row() {
                this.dialogButton($r('app.string.onboarding_got_it'), () => {})
              }.width('100%').justifyContent(FlexAlign.End)
            } else {
              if (this.vm.dialog !== 'leave') {
                Text(this.vm.dialog === 'retry' ? $r('app.string.dialog_message_edit_failed') : $r('app.string.edit_conflict_title'))
                  .fontSize(20).fontWeight(FontWeight.Bold).width('100%').fontColor(wikiTheme.primary)
              }
              Text(this.vm.dialog === 'leave' ? $r('app.string.dialog_message_leaving_edit') :
                this.vm.dialog === 'retry' ? (this.vm.args.errorMessage ?? '') : $r('app.string.edit_conflict_message'))
                .fontColor(wikiTheme.secondary).width('100%').fontSize(14)
              Row() {
                if (this.vm.dialog === 'leave') {
                  this.dialogButton($r('app.string.dialog_message_leaving_edit_stay'), () => {})
                  this.dialogButton($r('app.string.dialog_message_leaving_edit_leave'), () => { this.leave() })
                } else if (this.vm.dialog === 'retry') {
                  this.dialogButton($r('app.string.dialog_message_edit_failed_cancel'), () => {})
                  this.dialogButton($r('app.string.dialog_message_edit_failed_retry'), () => { this.next() })
                } else {
                  this.dialogButton($r('app.string.edit_conflict_dialog_ok_button_text'), () => {})
                }
              }.width('100%').justifyContent(FlexAlign.End)
            }
          }.width('100%').padding(24).backgroundColor(wikiTheme.paper).borderRadius(28)
        }
      }.width('100%').padding({ left: 24, right: 24 })
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack() {
        Column() {
          this.renderToolbar()
          Stack({ alignContent: Alignment.TopStart }) {
            if (this.vm.error) {
              WikiErrorView({ caught: this.vm.error, retryForGenericError: true,
                retryClickListener: () => { this.vm.loaded() }, backClickListener: () => { this.back() } })
                .padding({ left: 16, right: 16 }).backgroundColor(wikiTheme.paper)
            } else if (this.vm.captcha) {
              Scroll() {
                CaptchaHandler({ wiki: this.vm.args.wikiSite ?? '', source: this.vm.challenge, token: this.vm.token,
                  onTokenChange: (v: string) => { this.vm.token = v }, onSubmit: () => { this.next() },
                  onRefresh: () => { this.vm.token = ''; this.vm.challenge = this.vm.args.captchaImage ?? '' },
                  onRequestAccount: () => { this.external(this.str($r('app.string.android_app_request_an_account_url'))) } })
              }.width('100%').height('100%').align(Alignment.TopStart)
            } else if (this.vm.stage === 0) {
              this.source()
            } else if (this.vm.stage === 1) {
              this.preview()
            } else {
              this.summary()
            }
            if (this.vm.busy) {
              Progress({ value: 0, total: 100, type: ProgressType.Linear }).width('100%').color(wikiTheme.progressive)
                .style({ strokeWidth: 4 }).hitTestBehavior(HitTestMode.None)
            }
          }.layoutWeight(1).width('100%')
        }.width('100%').height('100%')
        if (this.vm.dialog) {
          this.popup()
        }
        if (this.confirmExit) {
          Stack() {
            EditSectionActivityDialog({ onConfirmAbandon: () => {
              this.confirmExit = false
              this.afterConfirm()
            }, onDismiss: () => { this.confirmExit = false } })
          }.width('100%').height('100%').backgroundColor($r('app.color.black_70'))
        }
      }.width('100%').height('100%')
      .bindSheet(this.themeChooser || this.linkPreview || this.reference, this.sharedSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.themeChooser = false; this.linkPreview = false; this.reference = false }
      })
    }.hideTitleBar(true).backgroundColor(wikiTheme.background)
    .onReady(async (ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      MediaWikiService.bindContext(this.getUIContext().getHostContext() as common.UIAbilityContext)
      void this.vm.initialize((ctx.pathInfo.param as EditArgs) ?? {}).then(async () => {
        if (this.vm.addImage() && this.vm.allowed) {
          try { await this.vm.loadSection() } catch { return }
          this.insertMedia()
        } else if (this.vm.end > this.vm.start) {
          this.select()
        }
        if (!this.vm.allowed && !this.vm.error) {
          this.getUIContext().getPromptAction().showToast({
            message: this.vm.args.errorMessage ?? $r('app.string.page_protected_can_not_edit_title')
          })
        }
      })
    })
    .onBackPressed(() => { this.back(); return true })
  }

  aboutToDisappear(): void {
    this.vm.dispose()
  }
}

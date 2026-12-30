import { RoutePayload } from '../launch/RoutePayload'
import { ComponentContent } from '@kit.ArkUI'
import promptAction from '@ohos.promptAction'
import { common } from '@kit.AbilityKit'
import { MediaWikiService } from '../shared/MediaWikiService'
import { i18n } from '@kit.LocalizationKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { CaptchaHandler } from '../configuration/components/CaptchaHandler/CaptchaHandler'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { DescriptionParams, DescriptionResult } from './model/DescriptionEditPage/DescriptionParams'
import { DescriptionEditPageViewModel } from './viewmodel/DescriptionEditPageViewModel'
import { SuggestionOptions, suggestionContent, reportContent } from './components/DescriptionEditPage/Suggestions'
import { ImagePreviewDialog } from '../media/components/ImagePreviewDialog/ImagePreviewDialog'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'
import { showDarkSystemBars, restoreSystemBars, SystemBarSnapshot } from '../configuration/SystemBars'
import { pasteboard } from '@kit.BasicServicesKit'
import { systemShare } from '@kit.ShareKit'
import { uniformTypeDescriptor } from '@kit.ArkData'

@Builder
export function DescriptionEditPageBuilder() {
  DescriptionEditPage()
}

@ComponentV2
export struct DescriptionEditPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: DescriptionEditPageViewModel = new DescriptionEditPageViewModel()
  @Local imagePreview: boolean = false
  @Local linkPreview: boolean = false
  private previousBars?: SystemBarSnapshot
  private barsVisible: boolean = false

  @Builder
  private previewSheet() {
    if (this.imagePreview) {
      ImagePreviewDialog({ summary: {
        title: this.vm.source.title ?? this.vm.source.pageTitle?.text ?? '',
        displayTitle: this.vm.source.displayTitle ?? this.vm.source.pageTitle?.displayText ?? '',
        lang: this.vm.source.lang ?? this.vm.lang,
        description: this.vm.source.description, thumbnailUrl: this.vm.source.thumbnailUrl
      }, action: this.vm.action, onDismiss: () => { this.imagePreview = false } })
    } else if (this.linkPreview) {
      LinkPreviewDialog({ data: {
        title: this.vm.previewSummary.displayTitle ?? this.vm.previewSummary.title ?? '',
        pageUri: this.vm.previewUri(),
        extractHtml: this.vm.previewSummary.extractHtml ?? '', thumbnailUrl: this.vm.previewSummary.thumbnailUrl
      }, state: this.vm.previewState, onDismiss: () => { this.linkPreview = false },
      onShare: () => this.sharePreview(),
      onCopyLink: (url: string) => {
        pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url))
          .then(() => this.notify($r('app.string.address_copied')))
          .catch(() => this.notify($r('app.string.error_unknown')))
      },
      onOpenPage: (newTab: boolean) => {
        this.linkPreview = false
        this.pathStack.pushPathByName('PagePage', { title: this.vm.previewSummary.pageTitle?.text ??
          this.vm.previewSummary.title,
          newTab: newTab } as RoutePayload)
      } })
    }
  }
  @Local focused: boolean = false
  @Local moving: boolean = false
  private input: TextAreaController = new TextAreaController()
  private scroll: Scroller = new Scroller()
  private choices?: ComponentContent<SuggestionOptions>
  private report?: ComponentContent<SuggestionOptions>
  private highlightTimer: number = -1
  private popupTimer: number = -1
  private attached: boolean = true
  private tutorialPending: boolean = false

  aboutToDisappear(): void {
    this.attached = false
    clearTimeout(this.highlightTimer)
    clearTimeout(this.popupTimer)
    this.vm.dispose()
  }

  @Builder
  private suggestionTip() {
    Row() {
      Text($r('app.string.description_edit_suggested_description_button_tooltip'))
        .fontSize(14).fontColor(wikiTheme.primary).layoutWeight(1)
      Image($r('app.media.ic_close_black_24dp')).width(24).height(24)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => { this.vm.tooltip = false })
    }.padding(12).width(280).backgroundColor(wikiTheme.paper)
  }

  private stringValue(resource: Resource): string {
    return this.getUIContext().getHostContext()?.resourceManager.getStringSync(resource.id) ?? ''
  }

  private language(code: string): string {
    return i18n.System.getDisplayLanguage(code, i18n.System.getSystemLanguage())
  }

  private label(): Resource {
    if (!this.vm.translate()) {
      return this.vm.caption() ? $r('app.string.description_edit_add_caption_label') :
        $r('app.string.description_edit_article_description_label')
    }
    const name = this.language(this.vm.source.lang ?? this.vm.lang)
    return this.vm.caption() ? $r('app.string.description_edit_translate_caption_label_per_language', name) :
      $r('app.string.description_edit_translate_article_description_label_per_language', name)
  }

  private hint(): Resource {
    const name = this.language(this.vm.lang)
    if (this.vm.caption()) {
      return $r('app.string.description_edit_translate_caption_hint_per_language', name)
    }
    return this.vm.translate() ? $r('app.string.description_edit_translate_article_description_hint_per_language', name) :
      $r('app.string.description_edit_text_hint')
  }

  private feedback(): ResourceStr {
    const msg = this.vm.message
    if (msg?.id === $r('app.string.description_verification_notice').id) {
      const name = this.language(this.vm.lang)
      return $r('app.string.description_verification_notice', name, name)
    }
    return msg ?? ''
  }

  private notice(): string {
    const type = this.vm.caption() ? $r('app.string.suggested_edits_image_caption_license_notice') :
      this.vm.localWiki() ? $r('app.string.edit_save_action_license_logged_in') :
      this.vm.summary.description ? $r('app.string.description_edit_license_notice') :
      $r('app.string.suggested_edits_license_notice')
    return this.stringValue(type).replace(/%1\$s/g, this.stringValue($r('app.string.terms_of_use_url')))
      .replace(/%2\$s/g, this.stringValue(this.vm.localWiki() ? $r('app.string.cc_by_sa_4_url') : $r('app.string.cc_0_url')))
  }

  private notify(message: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message: message })
  }

  private visit(url: string): void {
    if (url === 'https://#login') {
      this.pathStack.pushPathByName('LoginPage', { login_request_source: 'edit' } as RoutePayload, (info: PopInfo) => {
        if (info.result === 1 || info.result === true) {
          this.vm.signedIn = true
          this.notify($r('app.string.login_success_toast'))
        }
      })
    } else if (/^https?:\/\//.test(url)) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      context.startAbility({ action: 'ohos.want.action.viewData', uri: url })
        .catch(() => this.notify($r('app.string.error_unknown')))
    }
  }

  private learn(): void {
    this.visit(this.stringValue(this.vm.caption() ? $r('app.string.description_edit_image_caption_learn_more_url') :
      this.vm.lang === 'en' ? $r('app.string.short_description_help_url_en') :
      $r('app.string.description_edit_description_learn_more_url')))
  }

  private preview(): void {
    this.input.stopEditing()
    if (this.vm.caption()) {
      // OVERLAY: ImagePreviewDialog
      this.imagePreview = true
    } else {
      // OVERLAY: LinkPreviewDialog
      this.linkPreview = true
      void this.vm.loadPreview()
    }
  }

  private sharePreview(): void {
    const title = (this.vm.previewSummary.displayTitle ?? this.vm.previewSummary.title ?? '').replace(/<[^>]*>/g, '')
    const url = this.vm.previewUri()
    const suffix = url.includes('?') ? '&wprov=sfla1' : '?wprov=sfla1'
    const data = new systemShare.SharedData({
      utd: uniformTypeDescriptor.UniformDataType.PLAIN_TEXT, content: `${title}\n${url}${suffix}`, title: title
    })
    new systemShare.ShareController(data).show(this.getUIContext().getHostContext() as common.UIAbilityContext, {})
      .catch(() => this.notify($r('app.string.error_unknown')))
  }

  private save(): void {
    this.vm.publish((prompt: boolean, result: DescriptionResult) => {
      if (prompt) {
        this.pathStack.pushPathByName('DescriptionEditSuccessPage', { invokeSource: result.intentExtraInvokeSource } as RoutePayload,
          () => { this.pathStack.pop(1) })
      } else {
      result.resultCode = 1
      this.pathStack.pop(result)
      }
    }, (message: ResourceStr) => this.notify(message))
  }

  private closeDialog(reporting: boolean): void {
    const dialog = reporting ? this.report : this.choices
    if (dialog) {
      this.getUIContext().getPromptAction().closeCustomDialog(dialog)
    }
  }

  private replaceText(value: string): void {
    this.vm.change(value.slice(0, 250))
    this.getUIContext().getFocusController().requestFocus('descriptionInput')
    this.input.caretPosition(this.vm.text.length)
  }

  private showDialog(reporting: boolean): void {
    this.vm.tooltip = false
    this.input.stopEditing()
    const options: SuggestionOptions = {
      model: this.vm,
      close: () => this.closeDialog(reporting),
      select: (value: string) => {
        this.closeDialog(false)
        this.replaceText(value)
      },
      flag: (value: string) => {
        this.vm.beginReport(value)
        this.showDialog(true)
      },
      submit: () => {
        this.closeDialog(true)
        if (this.vm.report()) {
          this.closeDialog(false)
          this.notify($r('app.string.suggested_edits_suggestion_report_submitted'))
        }
      }
    }
    const content = new ComponentContent<SuggestionOptions>(this.getUIContext(),
      reporting ? wrapBuilder(reportContent) : wrapBuilder(suggestionContent), options)
    if (reporting) {
      this.report = content
    } else {
      this.choices = content
    }
    this.getUIContext().getPromptAction().openCustomDialog(content, {
      width: '88%', cornerRadius: 28, backgroundBlurStyle: BlurStyle.NONE, backgroundColor: wikiTheme.paper,
      onDidDisappear: () => { content.dispose() }
    } as promptAction.BaseDialogOptions)
  }

  private voice(): void {
    // TODO(data-layer) RecognizerIntent result or unavailable service.
    if (this.vm.params.voiceResult) {
      this.replaceText(this.vm.params.voiceResult)
    } else {
      this.notify($r('app.string.error_voice_search_not_available'))
    }
  }

  private accent(): ResourceColor {
    return this.vm.message ? (this.vm.valid ? $r('app.color.yellow700') : $r('app.color.red700')) :
      this.focused ? wikiTheme.progressive : wikiTheme.placeholder
  }

  @Builder
  renderToolbar() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Row() {
        Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(this.vm.dark() ? Color.White : wikiTheme.primary))
          .accessibilityText($r('app.string.description_edit_cancel_hint')).accessibilityDescription($r('app.string.description_edit_cancel_hint'))
          .onClick(() => {
            if (!this.vm.cancel()) {
              this.pathStack.pop()
            }
          })
        Text(this.vm.header()).layoutWeight(1).fontWeight(FontWeight.Bold).maxLines(1)
          .fontSize(20).minFontSize(12).maxFontSize(20).textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor(this.vm.dark() ? Color.White : wikiTheme.primary).margin({ left: 16, bottom: 2 })
        Text($r('app.string.description_edit_save')).fontSize(16).fontWeight(FontWeight.Medium)
          .height(48).padding({ left: 16, right: 16 }).enabled(this.vm.ready()).opacity(this.vm.saving ? 0.5 : 1)
          .fontColor(this.vm.dark() ? Color.White : (this.vm.ready() || this.vm.saving) ?
            wikiTheme.progressive : wikiTheme.placeholder).onClick(() => this.save())
      }.width('100%').height(56).padding({ left: 4, right: 4 })
      if (this.vm.loading || this.vm.saving) {
        Row() {
          Divider().strokeWidth(4).color(wikiTheme.progressive).width('35%')
            .translate({ x: this.moving ? '290%' : '-100%' })
            .onAppear(() => {
              this.getUIContext().animateTo({ duration: 1200, iterations: -1, curve: Curve.EaseInOut }, () => {
                this.moving = true
              })
            }).onDisAppear(() => { this.moving = false })
        }.width('100%').height(4).clip(true).backgroundColor(wikiTheme.border)
      }
    }.width('100%').background(this.vm.dark() ? Color.Black : wikiTheme.paper,
      { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.TOP] })
  }

  @Builder
  suggestionChip() {
    Row({ space: 8 }) {
      if (this.vm.requesting) {
        LoadingProgress().width(20).height(20).color(wikiTheme.primary)
      } else {
        Image($r('app.media.ic_robot_24')).width(20).height(20).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
      }
      Text($r('app.string.description_edit_suggested_description_button_text')).fontSize(14).fontColor(wikiTheme.primary)
    }.height(32).padding({ left: 12, right: 12 }).backgroundColor(wikiTheme.background)
    .border({ radius: 8, color: wikiTheme.border, width: 1 }).enabled(!this.vm.requesting)
    .onClick(() => this.showDialog(false))
    .bindPopup(this.vm.tooltip, {
      builder: this.suggestionTip,
      placement: Placement.Bottom, autoCancel: true,
      onStateChange: (event) => {
        if (!event.isVisible) {
          this.vm.tooltip = false
          this.popupTimer = setTimeout(() => {
            if (this.attached && !this.vm.review) {
              this.getUIContext().getFocusController().requestFocus('descriptionInput')
            }
          }, 500)
        }
      }
    })
  }

  @Builder
  field() {
    Column() {
      Row() {
        Column() {
          if (this.focused || this.vm.text.length > 0) {
            Text(this.hint()).fontSize(12).fontColor(this.accent()).width('100%')
          }
          TextArea({ text: this.vm.text, controller: this.input, placeholder: this.focused ? '' : this.hint() })
            .id('descriptionInput').defaultFocus(true).enabled(this.vm.allowed()).maxLength(250)
            .enterKeyType(EnterKeyType.Done).width('100%').fontSize(16).fontColor(wikiTheme.primary)
            .placeholderColor(wikiTheme.placeholder).lineHeight(25).padding(0).backgroundColor(Color.Transparent)
            .onChange((text: string) => this.vm.change(text))
            .onSubmit(() => {
              if (this.vm.ready()) {
                this.save()
              }
            })
            .onFocus(() => { this.focused = true }).onBlur(() => { this.focused = false })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start).padding({ top: 8, bottom: 8, left: 16, right: 12 })
        if (this.vm.message) {
          Image(this.vm.valid ? $r('app.media.ic_warning_24') : $r('app.media.ic_error_black_24dp'))
            .width(48).height(48).padding(12).supportSvg2(true).colorFilter(tintFilter(this.accent()))
        } else if (this.vm.params.voiceResult !== undefined) {
          Image($r('app.media.ic_mic_black_24dp')).width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
            .accessibilityText($r('app.string.description_edit_voice_input_description')).accessibilityDescription($r('app.string.description_edit_voice_input_description')).onClick(() => this.voice())
        }
      }.width('100%').constraintSize({ minHeight: 56 }).backgroundColor(wikiTheme.background)
      .borderRadius({ topLeft: 4, topRight: 4 }).borderWidth({ bottom: this.focused ? 2 : 1 }).borderColor(this.accent())
      Row() {
        if (this.vm.message) {
          Text(this.feedback()).layoutWeight(1).fontSize(12).fontColor(this.accent())
            .onAppear(() => { this.scroll.scrollEdge(Edge.Bottom) })
        } else if (this.vm.requesting || this.vm.suggestions.length) {
          this.suggestionChip()
        }
        Blank()
        Text(this.vm.text.length.toString() + ' / ' + (this.vm.lang === 'en' ? '90' : '250')).fontSize(12)
          .fontColor(this.vm.lang === 'en' && this.vm.text.length > 90 ? $r('app.color.red700') : wikiTheme.placeholder)
      }.width('100%').padding({ left: 16, right: 16, top: 4 }).alignItems(VerticalAlign.Top)
    }.width('100%').padding({ left: 16, right: 16, top: 15, bottom: 7 })
  }

  @Builder
  edit() {
    Scroll(this.scroll) {
      Column() {
        if (this.vm.excerpt()) {
          Column() {
            Text(this.label()).fontColor(wikiTheme.placeholder).fontWeight(FontWeight.Medium).fontSize(12)
            Text(this.vm.excerpt()).width('100%').fontSize(16).fontColor(wikiTheme.primary)
              .maxLines(4).lineHeight(25).textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ top: 2, bottom: 8 })
          }.width('100%').padding({ top: 15, left: 28, right: 28 }).alignItems(HorizontalAlign.Start)
          .onClick(() => this.preview())
        }
        this.field()
        Row() {
          Text(this.vm.caption() ? $r('app.string.description_edit_image_caption_learn_more') :
            $r('app.string.description_edit_learn_more')).fontSize(16).fontColor(wikiTheme.progressive).layoutWeight(1)
          Image($r('app.media.ic_open_in_new_black_24px')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        }.width('100%').padding({ left: 28, right: 28 }).constraintSize({ minHeight: 48 }).margin({ top: 48 })
        .onClick(() => this.learn())
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
    Divider().color(wikiTheme.border).strokeWidth(1)
    Row() {
      Image($r('app.media.ic_keyboard_arrow_up_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
      Text(this.vm.title().replace(/<[^>]+>/g, '').replace(/^[^:]+:/, '')).fontFamily('serif')
        .fontSize(14).fontColor(wikiTheme.primary).lineHeight(23).maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1).margin({ right: 16 })
      if (this.vm.summary.thumbnailUrl) {
        Image(this.vm.summary.thumbnailUrl).width(40).height(40).objectFit(ImageFit.Cover).margin({ right: 16 })
      }
    }.width('100%').height(56).onClick(() => this.preview())
  }

  @Builder
  license() {
    if (!this.vm.caption()) {
      Divider().color(wikiTheme.border).strokeWidth(0.5)
    }
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Image($r('app.media.ic_license_cc')).width(24).height(24).supportSvg2(true)
          .colorFilter(tintFilter(this.vm.dark() ? wikiTheme.placeholder : $r('app.color.gray500')))
        Column() {
          HtmlText({ text: this.notice(), color: this.vm.dark() ? wikiTheme.placeholder : $r('app.color.gray500'),
            linkStyle: this.vm.dark() ? wikiTheme.placeholder : wikiTheme.progressive,
            linkInteractionListener: (url: string) => this.visit(url) })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%')
      if (!this.vm.signedIn) {
        Column() {
          HtmlText({ text: this.stringValue($r('app.string.edit_anon_warning')),
            color: this.vm.dark() ? wikiTheme.placeholder : $r('app.color.gray500'),
            linkStyle: this.vm.dark() ? wikiTheme.placeholder : wikiTheme.progressive,
            linkInteractionListener: (url: string) => this.visit(url) })
        }.width('100%').padding({ left: 32 }).alignItems(HorizontalAlign.Start)
      }
    }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
  }

  @Builder
  reviewArticle() {
    Scroll() {
      Column() {
        if (this.vm.summary.thumbnailUrl) {
          Image(this.vm.summary.thumbnailUrl).width('100%').height(192).objectFit(ImageFit.Cover)
        }
        Divider().color(wikiTheme.border).strokeWidth(1)
        Column() {
          HtmlText({ text: this.vm.title(), style: { size: 24, family: 'serif' }, color: wikiTheme.primary,
            maxLines: 2, lineHeight: 32 }).margin({ top: 20 })
          Text(this.vm.text.trim()).fontSize(14).fontColor(wikiTheme.placeholder).lineHeight(23).margin({ top: 5 })
          Divider().color(wikiTheme.border).width(60).strokeWidth(1).margin({ top: 19 })
          HtmlText({ text: this.vm.summary.extractHtml ?? '', style: { size: 16 }, color: wikiTheme.primary,
            maxLines: this.vm.summary.thumbnailUrl ? 2 : 5, lineHeight: 29 }).margin({ top: 15, bottom: 24 })
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
  }

  @Builder
  reviewImage() {
    Stack({ alignContent: Alignment.BottomStart }) {
      if (this.vm.summary.thumbnailUrl) {
        Image(this.vm.summary.thumbnailUrl).width('100%').height('100%').objectFit(ImageFit.Contain)
      }
      Text(this.vm.text.trim()).fontColor($r('app.color.gray100')).fontSize(16).lineHeight(28)
        .copyOption(CopyOptions.LocalDevice).width('100%').padding({ top: 36, bottom: 16, left: 16, right: 16 })
        .linearGradient({ direction: GradientDirection.Bottom, colors: [[Color.Transparent, 0], [$r('app.color.black_30'), 1]] })
    }.width('100%').layoutWeight(1)
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        if (this.vm.captcha) {
          Scroll() {
            CaptchaHandler({ wiki: this.vm.lang, source: this.vm.captchaImageUrl(), token: this.vm.token,
              isModal: true, onTokenChange: (v: string) => { this.vm.token = v },
              onRefresh: () => { void this.vm.refreshCaptcha() }, onSubmit: () => this.save(),
              onRequestAccount: () => {
                const link = this.stringValue($r('app.string.edit_section_captcha_request_an_account_message'))
                  .match(/href="([^"]+)"/)
                if (link) {
                  this.visit(link[1])
                }
              } })
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        } else if (this.vm.review) {
          if (this.vm.caption()) {
            this.reviewImage()
          } else {
            this.reviewArticle()
          }
          this.license()
        } else {
          this.edit()
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .bindSheet(this.imagePreview || this.linkPreview, this.previewSheet(), {
        height: this.imagePreview ? 280 : SheetSize.LARGE,
        detents: this.imagePreview ? [280, SheetSize.LARGE] : [SheetSize.LARGE],
        dragBar: this.imagePreview, showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.imagePreview = false; this.linkPreview = false }
      })
      .direction(i18n.isRTL(this.vm.translate() && !this.vm.review ? this.vm.source.lang ?? this.vm.lang :
        this.vm.lang) ? Direction.Rtl : Direction.Ltr)
      .background(this.vm.dark() ? Color.Black : wikiTheme.paper, { ignoresLayoutSafeAreaEdges: [LayoutSafeAreaEdge.BOTTOM] })
    }.hideTitleBar(true).backgroundColor(this.vm.dark() ? Color.Black : wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.attached = true
      this.pathStack = ctx.pathStack
      MediaWikiService.bindContext(this.getUIContext().getHostContext() as common.UIAbilityContext)
      const params = (ctx.pathInfo.param ?? {}) as DescriptionParams
      this.vm.init(params, (message: ResourceStr) => this.notify(message),
        this.getUIContext().getHostContext() as common.UIAbilityContext)
      this.tutorialPending = this.vm.tutorial()
    })
    .onShown(() => {
      if (this.vm.review) {
        this.barsVisible = true
        void showDarkSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext)
          .then((previous: SystemBarSnapshot | undefined) => {
            this.previousBars = previous
            if (!this.barsVisible) void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, previous)
          })
      }
      if (this.tutorialPending) {
        this.tutorialPending = false
        this.pathStack.pushPathByName('DescriptionEditTutorialPage', { showAIOnBoarding: true } as RoutePayload)
      } else if (!this.vm.review) {
        this.highlightTimer = setTimeout(() => {
          if (this.vm.allowed() && !this.vm.review) {
            this.getUIContext().getFocusController().requestFocus('descriptionInput')
            const highlight = this.vm.params.highlightText
            const start = highlight ? this.vm.text.indexOf(highlight) : -1
            if (highlight && start >= 0) {
              this.input.setTextSelection(start, start + highlight.length)
            } else {
              this.input.caretPosition(this.vm.text.length)
            }
          }
        }, 500)
      }
    })
    .onHidden(() => {
      this.barsVisible = false
      void restoreSystemBars(this.getUIContext().getHostContext() as common.UIAbilityContext, this.previousBars)
    })
    .onBackPressed(() => this.vm.cancel())
  }
}

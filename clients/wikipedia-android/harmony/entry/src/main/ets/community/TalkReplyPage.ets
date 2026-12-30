import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { SyntaxHighlightViewAdapter } from '../configuration/components/SyntaxHighlightViewAdapter/SyntaxHighlightViewAdapter'
import { TalkReplyPageViewModel } from './viewmodel/TalkReplyPageViewModel'
import { TalkReplyArgs } from './model/TalkReplyPage/TalkReplyModels'
import { InsertMediaResult } from '../contributions/model/InsertMediaPage/InsertMediaImage'
import { TalkLocalStore } from './model/TalkLocalStore'

interface WikiTextPopResult { resultWikiText?: string }

@Builder
export function TalkReplyPageBuilder() {
  TalkReplyPage()
}

@ComponentV2
export struct TalkReplyPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TalkReplyPageViewModel = new TalkReplyPageViewModel()
  @Local dialog: string = ''
  @Local saveAsNew: boolean = true
  @Local templateSubject: string = ''
  @Local templateError: boolean = false
  @Local showLinkPreview: boolean = false
  @Local linkedPage: string = ''

  private str(resource: Resource): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(resource.id)
  }

  private external(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.openLink(url).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: url })
    })
  }

  private closeOrConfirm(): void {
    if (this.vm.preview) {
      this.vm.preview = false
    } else if (this.vm.modified) {
      this.dialog = 'exit'
    } else {
      this.vm.retainDraft()
      this.pathStack.pop(this.vm.result(0, 'backFromTopic'))
    }
  }

  private async goNext(): Promise<void> {
    if (this.vm.preview) {
      try {
        const revision = await this.vm.publish()
        this.pathStack.pop(this.vm.result(revision))
      } catch (error) {
        this.vm.errorMessage = (error as Error).message
        this.getUIContext().getPromptAction().showToast({ message: this.vm.errorMessage })
      }
      return
    }
    if (!this.vm.validate()) { return }
    if (this.vm.templateManagement) {
      try {
        const selected = this.vm.templates.find((item) => item.subject === this.vm.selectedTemplateSubject)
        await this.vm.saveTemplate(this.vm.subject.trim(), selected && !this.vm.exampleTemplate ? selected.id : 0)
        this.pathStack.pop(this.vm.result(0, 'ok'))
      } catch (error) { this.vm.errorMessage = (error as Error).message }
      return
    }
    if (this.vm.fromDiff && this.vm.modified &&
      (this.vm.subject !== this.vm.selectedTemplateSubject || this.vm.body !== this.vm.selectedTemplateBody)) {
      this.templateSubject = this.vm.subject
      this.dialog = 'template'
      return
    }
    await this.vm.preparePreview()
  }

  private async chooseTemplate(): Promise<void> {
    if (this.saveAsNew && this.templateSubject.trim().length === 0) {
      this.templateError = true
      return
    }
    if (this.saveAsNew && this.vm.templates.some((item) => item.subject === this.templateSubject)) {
      this.templateError = true
      return
    }
    try {
      const selected = this.vm.templates.find((item) => item.subject === this.vm.selectedTemplateSubject)
      await this.vm.saveTemplate(this.saveAsNew ? this.templateSubject : this.vm.subject.trim(),
        !this.saveAsNew && selected ? selected.id : 0)
      this.dialog = ''
      await this.vm.preparePreview()
    } catch (error) { this.vm.errorMessage = (error as Error).message }
  }

  private openPage(name: string): void {
    this.dialog = ''
    this.pathStack.pushPathByName(name, { pageTitle: this.vm.pageTitle, source: 'SOURCE_TALK_TOPIC' } as RoutePayload)
  }

  private openLogin(): void {
    this.dialog = ''
    this.pathStack.pushPathByName('LoginPage', { login_request_source: 'SOURCE_EDIT' } as RoutePayload, (popInfo: PopInfo) => {
      if (popInfo.result === true || popInfo.result === 1) {
        this.vm.loggedIn = true
        this.vm.showTempAccountInfo = false
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.login_success_toast') })
      }
    })
  }

  private insertMedia(): void {
    this.pathStack.pushPathByName('InsertMediaPage', { pageTitle: this.vm.pageTitle } as RoutePayload, (popInfo: PopInfo) => {
      // TODO(data-layer) Insert returned image title, caption, alt text, size, type and position at selection.
      const media = popInfo.result as InsertMediaResult | undefined
      if (media?.extraImageTitle) {
        const name = media.extraImageTitle.replace(/^File:/i, '')
        const parts = [name, media.resultImageSize, media.resultImagePos,
          media.resultImageAlt ? 'alt=' + media.resultImageAlt : '', media.resultImageCaption]
        this.vm.updateBody(this.vm.body + '\n[[File:' + parts.filter((part: string) => part.length > 0).join('|') + ']]')
      }
    })
  }

  private previewLink(title: string): void {
    this.linkedPage = title
    this.showLinkPreview = true
  }

  private handleLink(url: string): void {
    if (url.includes('File:')) {
      this.pathStack.pushPathByName('FilePagePage', { pageTitle: url, source: 'SOURCE_TALK_TOPIC' } as RoutePayload)
    } else {
      this.previewLink(url)
    }
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => this.closeOrConfirm())
      Text(this.vm.preview ? $r('app.string.edit_preview') :
        this.vm.templateManagement ? $r('app.string.talk_warn_saved_messages') :
        this.vm.isNewTopic() ? $r('app.string.talk_new_topic') :
        this.vm.parentSubject || $r('app.string.talk_no_subject'))
        .fontSize(20).fontColor(wikiTheme.primary).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1).onClick(() => this.openPage('PagePage'))
      Text(this.vm.preview ? $r('app.string.description_edit_save') :
        this.vm.templateManagement ? $r('app.string.talk_templates_new_message_save') : $r('app.string.edit_next'))
        .fontSize(14).fontColor(this.vm.canContinue() ? wikiTheme.progressive : wikiTheme.inactive)
        .padding({ left: 12, right: 16, top: 16, bottom: 16 })
        .onClick(async () => { if (this.vm.canContinue()) { await this.goNext() } })
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  private replyForm() {
    Scroll() {
      Column() {
        if (this.vm.topicId) {
          Column() {
            Row({ space: 8 }) {
              Image($r('app.media.ic_user_avatar')).width(24).height(24)
                .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
              Text(this.vm.topicAuthor).fontSize(16).fontColor(wikiTheme.progressive)
            }.width('100%').padding({ top: 16, left: 16, right: 16 })
            HtmlText({ text: this.vm.topicBody, color: wikiTheme.primary,
              linkInteractionListener: (url: string) => this.handleLink(url) })
            Row() {
              Text($r('app.string.talk_add_reply')).fontSize(14).fontColor(wikiTheme.paper)
                .padding({ left: 12, right: 12, top: 12, bottom: 12 })
                .backgroundColor(wikiTheme.progressive)
            }.width('100%').padding({ left: 52, top: 6, bottom: 16 })
          }.width('100%').alignItems(HorizontalAlign.Start)
          Divider().strokeWidth(0.5).color(wikiTheme.border)
        }
        if (this.vm.showSubject()) {
          TextInput({ text: this.vm.subject, placeholder: $r('app.string.talk_reply_subject') })
            .fontSize(16).fontColor(wikiTheme.primary).backgroundColor(wikiTheme.paper)
            .onChange((value: string) => this.vm.updateSubject(value))
            .width('100%').margin({ top: 16 })
          if (this.vm.subjectError) {
            Text($r('app.string.talk_subject_empty')).fontSize(12).fontColor(Color.Red)
          } else if (this.vm.duplicateSubject) {
            Text($r('app.string.talk_subject_duplicate')).fontSize(12).fontColor(Color.Red)
          }
        }
        TextArea({ text: this.vm.body,
          placeholder: this.vm.showSubject() ? $r('app.string.talk_message_hint') : $r('app.string.talk_reply_hint') })
          .fontSize(16).fontColor(wikiTheme.primary).backgroundColor(wikiTheme.paper)
          .padding({ top: 24, bottom: 10, left: 4, right: 4 })
          .onChange((value: string) => this.vm.updateBody(value))
          .width('100%').margin({ top: 16 })
        if (this.vm.bodyError) {
          Text($r('app.string.talk_message_empty')).fontSize(12).fontColor(Color.Red)
        }
        if (this.vm.mentionSuggestions.length > 0) {
          List() {
            ForEach(this.vm.mentionSuggestions, (name: string) => {
              ListItem() {
                Text(name).fontSize(16).fontColor(wikiTheme.primary).padding(12).width('100%')
              }.onClick(() => this.vm.addMention(name))
            }, (name: string) => name)
          }.width('100%').height(144).margin({ top: 8 })
        }
        if (this.vm.showTempAccountInfo) {
          Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ top: 16 })
          Row({ space: 12 }) {
            Image(this.vm.temporaryAccount ? $r('app.media.ic_temp_account') : $r('app.media.ic_anon_account'))
              .width(24).height(24).supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
            Text($r('app.string.temp_account_anon_edit_status',
              this.str($r('app.string.temp_accounts_help_url'))))
              .fontSize(14).fontColor(wikiTheme.secondary).layoutWeight(1)
          }.width('100%').padding({ top: 16, bottom: 16 }).onClick(() => { this.dialog = 'account' })
        }
        if (this.vm.fromDiff) {
          Row({ space: 12 }) {
            Image($r('app.media.ic_open_in_new_black_24px')).width(24).height(24)
              .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
            Text($r('app.string.talk_warn_learn_more_label')).fontSize(16).fontColor(wikiTheme.primary)
          }.height(48).width('100%').margin({ top: 8, bottom: 48 })
            .onClick(() => this.external(this.str($r('app.string.talk_warn_learn_more_url'))))
        }
      }.width('100%').alignItems(HorizontalAlign.Start)
        .padding({ left: 16, right: 16, bottom: 64 })
    }.width('100%').layoutWeight(1).align(Alignment.TopStart)
  }

  @Builder
  private previewContent() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Scroll() {
        Column() {
          HtmlText({ text: this.vm.previewHtml, color: wikiTheme.primary,
            linkInteractionListener: (url: string) => this.handleLink(url) })
        }.width('100%').padding({ left: 16, right: 16, bottom: 92 })
      }.width('100%').height('100%').align(Alignment.TopStart)
      Column() {
        Divider().strokeWidth(0.5).color(wikiTheme.border)
        Row({ space: 8 }) {
          Image($r('app.media.ic_license_cc')).width(24).height(24).supportSvg2(true)
            .colorFilter(tintFilter(wikiTheme.secondary))
          Text(this.vm.loggedIn ? $r('app.string.edit_save_action_license_logged_in',
            this.str($r('app.string.terms_of_use_url')), this.str($r('app.string.cc_by_sa_4_url'))) :
            $r('app.string.edit_save_action_license_anon',
              this.str($r('app.string.terms_of_use_url')), this.str($r('app.string.cc_by_sa_4_url'))))
            .fontSize(12).fontColor(wikiTheme.secondary).layoutWeight(1)
        }.padding(16).width('100%')
      }.width('100%').backgroundColor(wikiTheme.paper).hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').layoutWeight(1)
  }

  @Builder
  private modalContent() {
    if (this.dialog || this.showLinkPreview) {
      Column() {
        Column({ space: 12 }) {
          if (this.dialog === 'exit') {
            Text($r('app.string.talk_new_topic_exit_dialog_title')).fontSize(20).fontColor(wikiTheme.primary)
            Text($r('app.string.talk_new_topic_exit_dialog_message')).fontSize(16).fontColor(wikiTheme.secondary)
            Row({ space: 16 }) {
              Text($r('app.string.edit_abandon_confirm_no')).fontColor(wikiTheme.progressive)
                .onClick(() => { this.dialog = '' })
              Text($r('app.string.edit_abandon_confirm_yes')).fontColor(wikiTheme.progressive)
                .onClick(() => { this.dialog = ''; this.vm.retainDraft(); this.pathStack.pop(this.vm.result(0, 'backFromTopic')) })
            }.width('100%').justifyContent(FlexAlign.End)
          } else if (this.dialog === 'template') {
            Text($r('app.string.talk_warn_save_dialog_title')).fontSize(20).fontColor(wikiTheme.primary)
            Row({ space: 8 }) {
              Radio({ value: 'new', group: 'saveTemplate' }).checked(this.saveAsNew)
                .onChange(() => { this.saveAsNew = true })
              Text($r('app.string.talk_warn_save_dialog_message')).fontSize(16).fontColor(wikiTheme.primary)
            }.width('100%')
            TextInput({ text: this.templateSubject, placeholder: $r('app.string.talk_reply_subject') })
              .onChange((value: string) => { this.templateSubject = value; this.templateError = false })
            if (this.templateError) { Text($r('app.string.talk_subject_duplicate')).fontColor(Color.Red) }
            if (this.vm.selectedTemplateSubject && !this.vm.exampleTemplate) {
              Row({ space: 8 }) {
                Radio({ value: 'existing', group: 'saveTemplate' }).checked(!this.saveAsNew)
                  .onChange(() => { this.saveAsNew = false })
                Text($r('app.string.talk_warn_save_dialog_existing_update_message'))
                  .fontSize(16).fontColor(wikiTheme.primary)
              }.width('100%')
            }
            Row({ space: 16 }) {
              Text($r('app.string.talk_warn_save_dialog_dont_save')).fontColor(wikiTheme.progressive)
                .onClick(async () => { this.dialog = ''; await this.vm.preparePreview() })
              Text($r('app.string.talk_templates_new_message_save')).fontColor(wikiTheme.progressive)
                .onClick(async () => await this.chooseTemplate())
            }.width('100%').justifyContent(FlexAlign.End)
          } else if (this.dialog === 'account') {
            Text($r('app.string.temp_account_not_logged_in')).fontSize(20).fontColor(wikiTheme.primary)
            Text($r('app.string.temp_account_anon_dialog_body',
              this.str($r('app.string.temp_accounts_help_url')))).fontSize(16).fontColor(wikiTheme.secondary)
            Row({ space: 16 }) {
              Text($r('app.string.temp_account_dialog_ok')).fontColor(wikiTheme.progressive)
                .onClick(() => { this.dialog = '' })
              Text($r('app.string.create_account_login')).fontColor(wikiTheme.progressive)
                .onClick(() => this.openLogin())
            }.width('100%').justifyContent(FlexAlign.End)
          } else if (this.showLinkPreview) {
            Text(this.linkedPage).fontSize(20).fontColor(wikiTheme.primary)
            Row({ space: 16 }) {
              Text($r('app.string.temp_account_dialog_ok')).fontColor(wikiTheme.progressive)
                .onClick(() => { this.showLinkPreview = false })
              Text($r('app.string.talk_new_topic')).fontColor(wikiTheme.progressive)
                .onClick(() => { this.showLinkPreview = false; this.openPage('TalkTopicsPage') })
            }.width('100%').justifyContent(FlexAlign.End)
          }
        }.width('90%').padding(24).backgroundColor(wikiTheme.paper).borderRadius(12)
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
        .backgroundColor(withAlphaOf(wikiTheme.primary, 0.4))
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.renderToolbar()
          if (this.vm.preview) {
            this.previewContent()
          } else {
            this.replyForm()
            SyntaxHighlightViewAdapter({ pageTitle: this.vm.pageTitle, editText: this.vm.body,
              invokeSource: 'TALK_REPLY_ACTIVITY', isFromDiff: this.vm.fromDiff, showUserMention: true,
              requestInsertMedia: () => this.insertMedia(),
              onRequestInsertLink: () => this.previewLink(this.vm.pageTitle),
              onRequestInsertTemplate: () => this.pathStack.pushPathByName('TemplatesSearchPage', {} as RoutePayload, (info: PopInfo) => {
                const result = info.result as WikiTextPopResult | undefined
                if (result?.resultWikiText) this.vm.updateBody(this.vm.body + result.resultWikiText)
              }) })
          }
        }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
        if (this.vm.loading) {
          Progress({ value: 50, total: 100, type: ProgressType.Linear }).width('100%')
            .hitTestBehavior(HitTestMode.None)
        }
        this.modalContent()
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.setStore(new TalkLocalStore(this.getUIContext().getHostContext() as common.UIAbilityContext))
        this.vm.configure((ctx.pathInfo.param as TalkReplyArgs | undefined) || {})
      })
      .onBackPressed(() => {
        if (this.dialog) { this.dialog = ''; return true }
        if (this.showLinkPreview) { this.showLinkPreview = false; return true }
        if (this.vm.preview || this.vm.modified) { this.closeOrConfirm(); return true }
        return false
      })
  }
}

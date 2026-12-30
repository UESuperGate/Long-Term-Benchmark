import { ElementButton } from '../Button/Button'
import { ElementIconColorButton } from '../IconColorButton/IconColorButton'
import { ElementTextFormatting } from '../TextFormatting/TextFormatting'
import { Suggestion } from './TextComposerModels'
// Implementation: MessagesPage
// libraries/textcomposer/impl/src/main/kotlin/io/element/android/libraries/textcomposer/TextComposer.kt
@ComponentV2
export struct ElementTextComposer {
  @Param state?: Object = undefined
  @Param voiceMessageState?: Object = undefined
  @Param composerMode?: Object = undefined
  @Event onRequestFocus?: () => void
  @Event onSendMessage?: () => void
  @Event onResetComposerMode?: () => void
  @Event onAddAttachment?: () => void
  @Event onDismissTextFormatting?: () => void
  @Event onVoiceRecorderEvent?: (arg0: Object) => void
  @Event onVoicePlayerEvent?: (arg0: Object) => void
  @Event onSendVoiceMessage?: () => void
  @Event onDeleteVoiceMessage?: () => void
  @Event onError?: (arg0: Object) => void
  @Event onTyping?: (arg0: boolean) => void
  @Event onReceiveSuggestion?: (arg0: Suggestion) => void
  @Event onSelectRichContent?: (arg0: Object) => void
  @Event resolveMentionDisplay?: (arg0: string, arg1: string) => Object
  @Event resolveAtRoomMentionDisplay?: () => Object
  @Param showTextFormatting: boolean = false
  @Param isInThreadTimeline: boolean = false

  @Param draft: string = ''
  @Param reply?: string = undefined
  @Param encrypted: boolean = true
  @Param captionWarning: boolean = false
  @Param recordAllowed: boolean = true
  @Event onDraftChange?: (value: string) => void
  @Local input: string = ''
  @Local voice: string = 'idle'
  @Local warning: boolean = false
  @Local link: boolean = false
  @Local linkUrl: string = ''
  @Local label: string = ''
  aboutToAppear(): void { this.input = this.draft }
  @Monitor('draft')
  syncDraft(): void { this.input = this.draft }
  private update(value: string): void {
    this.input = value
    this.onDraftChange?.(value)
    this.onTyping?.(value.length > 0)
  }
  private format(index: number): void {
    if (index === 4) { this.label = this.input; this.linkUrl = ''; this.link = true; return }
    if (index === 8) { this.update(this.input.trimStart()); return }
    const tokens: string[] = ['**','*','<u>','~~','','- ','1. ','  ','','\x60','\x60\x60\x60','> ']
    this.update(tokens[index] + this.input + (index === 2 ? '</u>' : index < 4 || index === 9 || index === 10 ? tokens[index] : ''))
  }
  @Builder
  warningSheet() {
    Column({ space: 16 }) {
      Image($r('app.media.ic_compound_info_solid')).width(48).height(48)
      Text($r('app.string.screen_media_upload_preview_caption_warning')).fontColor($r('app.color.compound_text_primary'))
      ElementButton({ text: $r('app.string.action_ok'), fullWidth: true, variant: 'Outlined', uiOnClick: () => { this.warning = false } })
    }.padding(16)
  }
  @Builder
  linkEditor() {
    Column({ space: 12 }) {
      Text($r('app.string.rich_text_editor_create_link')).fontSize(22).fontColor($r('app.color.compound_text_primary'))
      TextInput({ text: this.label, placeholder: $r('app.string.common_text') }).onChange((v) => { this.label = v })
      TextInput({ text: this.linkUrl, placeholder: $r('app.string.rich_text_editor_url_placeholder') }).onChange((v) => { this.linkUrl = v })
      ElementButton({ text: $r('app.string.action_ok'), uiEnabled: this.linkUrl.length > 0, uiOnClick: () => {
        this.update('[' + (this.label || this.linkUrl) + '](' + this.linkUrl + ')')
        this.link = false
      } })
    }.padding(16)
  }
  @Builder
  endButton() {
    ElementIconColorButton({ imageVector: this.voice === 'recording' ? $r('app.media.ic_compound_stop_solid') :
      this.input.trim() || this.voice === 'preview' || this.composerMode === 'Attachment' || this.showTextFormatting ?
        $r('app.media.ic_compound_send_solid') : $r('app.media.ic_compound_mic_on_solid'),
      buttonSize: 'LargeLowPadding', uiOnClick: () => {
        if (this.voice === 'preview') { this.voice = 'idle'; this.onSendVoiceMessage?.() }
        else if (this.voice === 'recording') { this.voice = 'preview'; this.onVoiceRecorderEvent?.('stop') }
        else if (this.input.trim() || this.composerMode === 'Attachment') { this.onSendMessage?.(); this.update('') }
        else if (!this.showTextFormatting) {
          if (this.recordAllowed) { this.voice = 'recording' }
          this.onVoiceRecorderEvent?.('start')
        }
      } })
  }
  build() {
    Stack() {
    Column({ space: 4 }) {
      if (!this.encrypted) {
        Text($r('app.string.common_not_encrypted')).fontSize(12).fontColor($r('app.color.compound_text_secondary')).padding({ top: 16 })
      }
      Row() {
        if (this.composerMode !== 'Attachment' && !this.showTextFormatting) {
          ElementIconColorButton({ imageVector: this.voice === 'idle' ? $r('app.media.ic_compound_plus') : $r('app.media.ic_compound_delete'),
            buttonSize: 'LargeLowPadding', uiOnClick: () => {
              if (this.voice === 'idle') { this.onAddAttachment?.() }
              else { this.voice = 'idle'; this.onDeleteVoiceMessage?.() }
            } })
        }
        Column({ space: 4 }) {
          if (this.reply) {
            Row() {
              Text(this.reply).fontSize(14).maxLines(2).layoutWeight(1).fontColor($r('app.color.compound_text_secondary'))
              Image($r('app.media.ic_compound_close')).width(24).height(24).onClick(() => this.onResetComposerMode?.())
            }.width('100%').padding(8)
          }
          if (this.voice === 'idle') {
            Row() {
              TextArea({ text: this.input, placeholder: this.composerMode === 'Attachment' ?
                $r('app.string.rich_text_editor_composer_caption_placeholder') : this.isInThreadTimeline ? $r('app.string.action_reply_in_thread') : $r('app.string.rich_text_editor_composer_placeholder') })
                .maxLines(this.showTextFormatting ? 10 : 5).fontSize(16).fontColor($r('app.color.compound_text_primary'))
                .placeholderColor($r('app.color.compound_text_secondary')).backgroundColor(Color.Transparent).layoutWeight(1)
                .onChange((value) => this.update(value)).onFocus(() => this.onRequestFocus?.())
              if (this.captionWarning && !this.input) {
                Image($r('app.media.ic_compound_info_solid')).width(24).height(24).onClick(() => { this.warning = true })
              }
            }.width('100%')
          } else {
            Row({ space: 8 }) {
              if (this.voice === 'preview') {
                Image($r('app.media.ic_compound_play_solid')).width(24).height(24).onClick(() => this.onVoicePlayerEvent?.('play'))
              }
              Text(this.voice === 'recording' ? $r('app.string.a11y_voice_message_stop_recording') : $r('app.string.action_send_voice_message'))
                .fontSize(14).fontColor($r('app.color.compound_text_secondary'))
            }.padding(8)
          }
        }.constraintSize({ minHeight: 42 }).layoutWeight(1).justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.compound_bg_subtle_secondary')).border({ width: 0.5, radius: 20, color: $r('app.color.compound_border_disabled') })
        if (!this.showTextFormatting) { this.endButton() }
      }.width('100%').padding({ left: this.composerMode === 'Attachment' || this.showTextFormatting ? 12 : 3, right: 6, top: 5, bottom: 5 })
      if (this.showTextFormatting) {
        Row() {
          ElementIconColorButton({ imageVector: $r('app.media.ic_compound_close'), uiOnClick: () => this.onDismissTextFormatting?.() })
          ElementTextFormatting({ state: this.state, onFormat: (index: number) => this.format(index) }).layoutWeight(1)
          this.endButton()
        }.width('100%')
      }
    }.width('100%').bindSheet($$this.warning, this.warningSheet(), { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: $r('app.color.compound_bg_canvas_default') })
    }.width('100%').bindSheet($$this.link, this.linkEditor(), { height: SheetSize.FIT_CONTENT, showClose: false, backgroundColor: $r('app.color.compound_bg_canvas_default') })
  }
}

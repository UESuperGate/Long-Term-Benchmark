import { ActivityLogDetailData, ActivityLogDetailPageViewModel } from './viewmodel/ActivityLogDetailPageViewModel'
import { ActivityLogFormattableRange } from '../persistence/model/ActivityLogRecord'
import { common } from '@kit.AbilityKit'

@Builder
export function ActivityLogDetailPageBuilder() { ActivityLogDetailPage() }

@ComponentV2
export struct ActivityLogDetailPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: ActivityLogDetailPageViewModel = new ActivityLogDetailPageViewModel()
  @Local private documentationLabel: string = ''

  private openFlow(route: string, flow: string): void {
    if (!this.vm.hasItem || this.vm.rewindId.length === 0) return
    this.pathStack.pushPathByName(route, { site: this.vm.site, activityId: this.vm.activityId }, (info: PopInfo) => {
      if (info.result !== undefined && info.result !== null) {
        this.pathStack.pop({ extra_inner_flow: flow, result: info.result })
      }
    })
  }

  private openDocumentation(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.openLink('https://jetpack.com/support/backup/').catch(() => {})
  }

  @Builder
  private messageBody() {
    if (this.vm.messageRanges.length === 0) {
      Text(this.vm.message).fontSize(16).width('100%')
    } else {
      Text() {
        // FOREACH-KEY: span list rebuilt when message changes; index key tracks content order
        ForEach(this.buildMessageSpans(), (part: MessageSpanPart, index: number) => {
          Span(part.text)
            .fontSize(16)
            .fontColor(part.link ? $r('app.color.colorPrimary') : Color.Black)
            .onClick(() => {
              if (part.range) {
                const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
                this.vm.openMessageRange(ctx, part.range)
              }
            })
        }, (part: MessageSpanPart, index: number) => `${index}_${part.text}`)
      }.width('100%')
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_chevron_left_white_24dp')).width(24).height(24)
            .accessibilityText($r('app.string.back')).accessibilityDescription($r('app.string.back'))
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.activity_log_event')).fontSize(20).margin({ left: 16 }).layoutWeight(1)
        }.width('100%').height(56).padding({ left: 16, right: 16 })
        Scroll() {
          Column() {
            Row() {
              if (this.vm.actorIconUrl.length > 0) {
                Image(this.vm.actorIconUrl).width(36).height(36).borderRadius(18).margin({ right: 12 })
              } else if (this.vm.showJetpackIcon) {
                Image($r('app.media.ic_plans_white_24dp')).width(36).height(36).margin({ right: 12 })
              }
              Column() {
                if (this.vm.actorName.length > 0) { Text(this.vm.actorName).fontSize(14).fontWeight(FontWeight.Medium).maxLines(1) }
                if (this.vm.actorRole.length > 0) { Text(this.vm.actorRole).fontSize(12).maxLines(1) }
                if (this.vm.actorMetadata.length > 0) { Text(this.vm.actorMetadata).fontSize(12).maxLines(1) }
              }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ top: 2 })
              Column() {
                Text(this.vm.createdDate).fontSize(12)
                Text(this.vm.createdTime).fontSize(12)
              }.alignItems(HorizontalAlign.End).margin({ top: 2 })
            }.width('100%').alignItems(VerticalAlign.Top)
            Column() {
              if (this.vm.summary.length > 0) { Text(this.vm.summary).fontSize(16).width('100%') }
              if (this.vm.message.length > 0) { Column() { this.messageBody() }.width('100%').margin({ top: 8 }) }
            }.alignItems(HorizontalAlign.Start).width('100%').margin({ top: 32, bottom: 24 })
            if (this.vm.buttonsVisible && !this.vm.restoreHidden) {
              Row() {
                Image($r('app.media.ic_history_white_24dp')).width(24).height(24).margin({ right: 12 })
                Text($r('app.string.restore')).fontSize(14).textCase(TextCase.UpperCase)
              }.accessibilityText($r('app.string.restore'))
                .onClick(() => this.openFlow('RestorePage', 'extra_restore_inner_flow'))
            }
            if (this.vm.buttonsVisible) {
              Row() {
                Image($r('app.media.ic_download_white_24dp')).width(24).height(24).margin({ right: 12 })
                Text($r('app.string.backup_download_details_page_title')).fontSize(14).textCase(TextCase.UpperCase)
              }.margin({ top: 16 }).accessibilityText($r('app.string.backup_download_details_page_title'))
                .onClick(() => this.openFlow('BackupDownloadPage', 'extra_backup_download_inner_flow'))
            }
            if (this.vm.restoreHidden) {
              Text() {
                Span(this.multisiteMessagePrefix())
                Span(this.documentationLabel).fontColor($r('app.color.colorPrimary')).onClick(() => this.openDocumentation())
              }.fontSize(16).margin({ top: 24 })
            }
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
        }.align(Alignment.TopStart).layoutWeight(1).width('100%')
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.documentationLabel = this.getUIContext().getHostContext()?.resourceManager.getStringSync(
        $r('app.string.activity_log_visit_our_documentation_page').id) ?? ''
      const param = ctx.pathInfo.param as ActivityLogDetailData | undefined
      this.vm.initialize(param).then(() => {})
    })
  }

  private multisiteMessagePrefix(): string {
    const full = this.getUIContext().getHostContext()?.resourceManager.getStringSync(
      $r('app.string.activity_log_multisite_message').id, this.documentationLabel) ?? ''
    const idx = full.indexOf(this.documentationLabel)
    if (idx <= 0) {
      return full
    }
    return full.substring(0, idx)
  }

  private buildMessageSpans(): MessageSpanPart[] {
    const text = this.vm.message
    const ranges = this.vm.messageRanges
    const parts: MessageSpanPart[] = []
    let cursor = 0
  const sorted = [...ranges].sort((a, b) => a.start - b.start)
    for (const range of sorted) {
      if (range.start > cursor) {
        parts.push({ text: text.substring(cursor, range.start), link: false })
      }
      const slice = text.substring(range.start, range.end)
      parts.push({ text: slice, link: (range.url?.length ?? 0) > 0, range })
      cursor = range.end
    }
    if (cursor < text.length) {
      parts.push({ text: text.substring(cursor), link: false })
    }
    return parts
  }
}

interface MessageSpanPart {
  text: string
  link: boolean
  range?: ActivityLogFormattableRange
}

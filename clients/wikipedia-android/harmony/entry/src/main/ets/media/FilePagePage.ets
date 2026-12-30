import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { wikiTheme } from '../configuration/WikiTheme'
import { FilePageDetail, FilePageParams } from './model/FilePagePage/FilePageModels'
import { FilePagePageViewModel } from './viewmodel/FilePagePageViewModel'

@Builder
export function FilePagePageBuilder() {
  FilePagePage()
}

@ComponentV2
export struct FilePagePage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: FilePagePageViewModel = new FilePagePageViewModel()
  @Local private editNotice: boolean = false
  @Local private refreshing: boolean = false
  @Local private zoom: number = 1

  private toast(message: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message: message })
  }

  private save(): void {
    // TODO(data-layer) Download mediaInfo to the media library and report completion.
    this.toast($r('app.string.gallery_save_progress'))
  }

  private share(): void {
    // TODO(data-layer) Share the loaded image bitmap with title and original page URI.
    const uri = this.vm.params.fileUrl ??
      (typeof this.vm.params.thumbUrl === 'string' ? this.vm.params.thumbUrl : '')
    if (!uri) {
      return
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.sendData', type: 'text/plain',
      parameters: { 'ability.params.text': uri } }).catch(() => {
      this.toast($r('app.string.gallery_share_error'))
    })
  }

  private edit(kind: string): void {
    const target = kind === 'tags' ? 'SuggestedEditsImageTagEditPage' : 'DescriptionEditPage'
    const params: RoutePayload = kind === 'tags' ?
      { title: this.vm.params.title ?? '', invokeSource: 'FILE_PAGE_ACTIVITY' } :
      { title: this.vm.params.title ?? '', intentAction: 'ADD_CAPTION', invokeSource: 'FILE_PAGE_ACTIVITY' }
    this.pathStack.pushPathByName(target, params, (info: PopInfo) => {
      if (info.result) {
        this.editNotice = true
        this.vm.load()
      }
    })
  }

  private openLink(url: string): void {
    if (url.includes('/wiki/')) {
      this.pathStack.pushPathByName('PagePage', { title: decodeURIComponent(url.substring(url.indexOf('/wiki/') + 6)) } as RoutePayload)
      return
    }
    if (/^https?:\/\//i.test(url)) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {})
    }
  }

  @Builder
  private detail(row: FilePageDetail) {
    Column() {
      if (row.kind === 'captionAction' || row.kind === 'tagsAction') {
        Row() {
          Image($r('app.media.ic_add_gray_white_24dp')).width(24).height(24).margin({ right: 8 })
          Text(row.title).fontSize(14).fontColor(wikiTheme.progressive)
        }
        .height(48).justifyContent(FlexAlign.Start)
          .onClick(() => this.edit(row.kind === 'tagsAction' ? 'tags' : 'caption'))
      } else {
        Row() {
          Text(row.title).fontSize(14).fontColor(wikiTheme.placeholder).fontWeight(FontWeight.Medium)
            .layoutWeight(1)
          if (row.editable) {
            Image($r('app.media.ic_mode_edit_white_24dp')).width(40).height(40).padding(8)
              .onClick(() => this.edit(row.kind === 'tags' ? 'tags' : 'caption'))
          }
        }.margin({ top: 16, bottom: 2 })
        if (row.text || row.url) {
          Row() {
            Text(row.text || (this.vm.params.fromCommons ?
              $r('app.string.suggested_edits_image_preview_dialog_file_page_link_text') :
              $r('app.string.suggested_edits_image_preview_dialog_file_page_wikipedia_link_text')))
              .fontSize(20).fontWeight(FontWeight.Medium)
              .fontColor(row.url ? wikiTheme.progressive : wikiTheme.primary)
            if (row.url) {
              Image($r('app.media.ic_open_in_new_black_24px')).width(18).height(18).margin({ left: 6 })
            }
          }
          .justifyContent(FlexAlign.Start).margin({ bottom: 16 })
          .onClick(() => { if (row.url) { this.openLink(row.url) } })
        }
      }
      if (row.divider !== false) {
        Divider().strokeWidth(1).color(wikiTheme.border)
      }
    }.width('100%').padding({ left: 16, right: 16 })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).width(48).height(48).padding(12)
            .onClick(() => this.pathStack.pop())
          Text($r('app.string.file_page_activity_title')).fontSize(20).fontColor(wikiTheme.primary)
            .layoutWeight(1)
          if (this.vm.state === 'success') {
            Text('⋮').fontSize(24).fontColor(wikiTheme.primary).width(48).textAlign(TextAlign.Center)
              .bindMenu([
                { value: $r('app.string.view_featured_image_card_download'),
                  action: () => this.save(), enabled: !!this.vm.params.thumbUrl },
                { value: $r('app.string.gallery_menu_share'),
                  action: () => this.share(), enabled: !!this.vm.params.thumbUrl }
              ])
          }
        }.height(56).width('100%')

        if (this.editNotice) {
          Row() {
            Text($r('app.string.suggested_edits_image_tags_published')).layoutWeight(1)
            Text($r('app.string.suggested_edits_image_captions')).onClick(() => {
              this.editNotice = false
              this.pathStack.pushPathByName('SuggestionsPage', {} as RoutePayload)
            })
          }.padding(16).backgroundColor(wikiTheme.background)
        }

        if (this.vm.state === 'loading') {
          Progress({ value: 0, total: 100, type: ProgressType.Linear }).width('100%')
        } else if (this.vm.state === 'error') {
          Column() {
            WikiErrorView({ caught: this.vm.error, retryForGenericError: true,
              retryClickListener: () => this.vm.load(), backClickListener: () => this.pathStack.pop() })
          }.width('100%').padding({ top: 32 })
        } else {
          // REFRESH-REENTRY: Only the user pull callback loads again. No code sets refreshing true.
          Refresh({ refreshing: this.refreshing }) {
          Scroll() {
            Column() {
              Column() {
                Text(this.vm.params.fromCommons ?
                  $r('app.string.suggested_edits_image_preview_dialog_file_commons') :
                  $r('app.string.suggested_edits_image_preview_dialog_image'))
                  .fontSize(14).fontColor(wikiTheme.placeholder).margin({ top: 16, bottom: 2 })
                Text(this.vm.filename()).fontSize(20).fontColor(wikiTheme.primary).maxLines(3)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).margin({ bottom: 16 })
              }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 16, right: 16 })
              if (this.vm.params.thumbUrl) {
                Image(this.vm.params.thumbUrl).width('100%')
                  .aspectRatio((this.vm.params.thumbWidth ?? 1) / (this.vm.params.thumbHeight ?? 1))
                  .objectFit(ImageFit.Contain)
                  .scale({ x: this.zoom, y: this.zoom })
                  .gesture(PinchGesture().onActionUpdate((event: GestureEvent) => {
                    this.zoom = Math.max(1, event.scale)
                  }).onActionEnd(() => { this.zoom = 1 }).onActionCancel(() => { this.zoom = 1 }))
                  .enableAnalyzer(false)
              }
              ForEach(this.vm.detailRows(), (row: FilePageDetail, index: number) => {
                this.detail(row)
              }, (row: FilePageDetail, index: number) => `${index}:${row.text}:${row.url ?? ''}`)
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').height('100%').align(Alignment.TopStart)
          }.onRefreshing(() => {
            this.vm.load()
          }).width('100%').layoutWeight(1)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      this.vm.init((ctx.pathInfo.param ?? {}) as FilePageParams)
    })
  }
}

import { wikiTheme } from '../../../configuration/WikiTheme'
import { tintFilter } from '../../../configuration/IconTint'
import { HtmlText } from '../../../configuration/components/HtmlText/HtmlText'
import { LinkPreviewData, LinkPreviewState } from '../../model/LinkPreviewDialog/LinkPreviewData'
import { LinkPreviewDialogViewModel } from '../../viewmodel/LinkPreviewDialogViewModel'
import { SaveArticleSheetDialog } from '../../../collection/components/SaveArticleSheetDialog/SaveArticleSheetDialog'
import { WatchlistExpiryDialog } from '../../../community/components/WatchlistExpiryDialog/WatchlistExpiryDialog'

// The host mounts this component in a bottom sheet and supplies the loaded summary.
@ComponentV2
export struct LinkPreviewDialog {
  @Require @Param data: LinkPreviewData
  @Param state: LinkPreviewState = 'loading'
  @Event onDismiss: () => void = () => {}
  @Event onOpenPage: (inNewTab: boolean) => void = () => {}
  @Event onSaveArticle: () => void = () => {}
  @Event onShare: () => void = () => {}
  @Event onWatch: (unwatch: boolean) => void = () => {}
  @Event onCopyLink: (url: string) => void = () => {}
  @Event onViewMap: () => void = () => {}
  @Event onDirections: () => void = () => {}
  @Event onEditArticle: () => void = () => {}
  @Event onOpenGallery: (index: number) => void = () => {}
  @Event onOpenUserPage: () => void = () => {}
  @Local private vm: LinkPreviewDialogViewModel = new LinkPreviewDialogViewModel()
  @Local private childSheet: string = ''
  @Local private saved: boolean = false

  aboutToAppear(): void {
    this.vm.initialize(this.data, this.state)
    this.saved = this.data.isInReadingList ?? false
  }

  @Builder
  private nestedSheet() {
    if (this.childSheet === 'save') {
      SaveArticleSheetDialog({ article: { title: this.data.title,
        description: this.data.extractHtml.replace(/<[^>]*>/g, ''), thumbUrl: this.data.thumbnailUrl,
        isSaved: this.saved }, onToggleSaved: () => {
          this.saved = !this.saved
          this.childSheet = ''
        }, onDismiss: () => { this.childSheet = '' } })
    } else if (this.childSheet === 'watch') {
      WatchlistExpiryDialog({ pageTitle: { wikiSite: this.data.pageUri.match(/^https?:\/\/([^/]+)/)?.[1] ?? 'en', text: this.data.title,
        displayText: this.data.title },
        onWatch: async () => { this.onWatch(false); this.childSheet = ''; return '' },
        onDismiss: () => { this.childSheet = '' } })
    }
  }

  private openSave(): void {
    this.childSheet = 'save'
  }

  private openPage(inNewTab: boolean): void {
    this.onDismiss()
    this.onOpenPage(inNewTab)
  }

  private selectMenu(action: () => void): void {
    this.vm.menuOpen = false
    action()
  }

  @Builder
  private menuItem(label: ResourceStr, action: () => void) {
    Text(label).fontSize(16).fontColor(wikiTheme.primary)
      .width('100%').height(48).padding({ left: 16, right: 16 })
      .onClick(() => this.selectMenu(action))
  }

  @Builder
  private overflowMenu() {
    Column() {
      if (!this.data.fromPlaces) {
        this.menuItem($r('app.string.menu_page_add_to_list'), () => this.openSave())
        this.menuItem($r('app.string.menu_page_share'), () => this.onShare())
      } else {
        // Android shows Watch only for signed-in Places users; the host supplies that state.
        if (this.data.isWatched !== undefined) {
          Text(this.data.isWatched ? $r('app.string.menu_page_unwatch') :
            $r('app.string.menu_page_watch')).fontSize(16).fontColor(wikiTheme.primary)
            .width('100%').height(48).padding({ left: 16, right: 16 })
            .onClick(() => this.selectMenu(() => {
              if (this.data.isWatched) this.onWatch(true)
              else this.childSheet = 'watch'
            }))
        }
        this.menuItem($r('app.string.menu_long_press_open_in_new_tab'), () => this.openPage(true))
      }
      this.menuItem($r('app.string.menu_long_press_copy_page'), () => {
        this.onCopyLink(this.data.pageUri)
        this.onDismiss()
      })
      if (!this.data.fromPlaces && this.data.hasLocation) {
        this.menuItem($r('app.string.action_item_view_on_map'), () => {
          this.onViewMap()
          this.onDismiss()
        })
      }
      if (this.data.fromPlaces) {
        this.menuItem($r('app.string.button_get_directions'), () => this.onDirections())
      }
    }.width(252).backgroundColor(wikiTheme.paper).alignItems(HorizontalAlign.Start)
      .borderRadius(4).shadow({ radius: 8, color: wikiTheme.border, offsetX: 0, offsetY: 4 })
  }

  @Builder
  private errorContent() {
    Column() {
      Image(this.state === 'offline' ? $r('app.media.ic_no_article') :
        this.state === 'userMissing' ? $r('app.media.ic_userpage_error_icon') :
          $r('app.media.ic_error_black_24dp'))
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.secondary))
        .width(64).height(64).margin(16)
      if (this.state === 'offline') {
        Text($r('app.string.page_offline_notice_cannot_load_while_offline'))
          .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
        Text($r('app.string.page_offline_notice_add_to_reading_list'))
          .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
      } else if (this.state === 'missing') {
        Text($r('app.string.error_page_does_not_exist'))
          .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
      } else if (this.state === 'userMissing') {
        Text($r('app.string.error_user_page_does_not_exist', this.data.pageUri,
          this.data.title, this.data.title)).fontSize(16)
          .fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
          .onClick(() => this.onOpenUserPage())
      } else {
        Text($r('app.string.error_message_generic'))
          .fontSize(16).fontColor(wikiTheme.primary).textAlign(TextAlign.Center)
      }
    }.width('100%').margin({ top: 16, bottom: 16, left: 16, right: 16 })
  }

  @Builder
  private content() {
    Column() {
      if (this.data.isStubArticle) {
        Text($r('app.string.link_preview_stub_placeholder_text')).fontStyle(FontStyle.Italic)
          .fontSize(16).lineHeight(20.8).fontColor(wikiTheme.primary)
          .width('100%').padding({ left: 16, right: 16, top: 8 })
        Button($r('app.string.menu_edit_article')).buttonStyle(ButtonStyleMode.TEXTUAL)
          .fontColor(wikiTheme.progressive).margin({ left: 14, right: 14, top: 4 })
          .onClick(() => this.onEditArticle())
      } else {
        if (this.data.isDisambiguation) {
          Text($r('app.string.link_preview_disambiguation_description'))
            .fontSize(16).fontColor(wikiTheme.primary).width('100%')
            .padding({ left: 16, right: 16, top: 8 })
        }
        HtmlText({ text: this.data.extractHtml, style: { size: 16 }, lineHeight: 20.8,
          color: wikiTheme.primary })
          .width('100%').padding({ left: 16, right: 16, top: 8 })
        if (this.data.galleryUrls && this.data.galleryUrls.length > 0) {
          Scroll() {
            Row({ space: 4 }) {
              ForEach(this.data.galleryUrls, (url: string, index: number) => {
                Image(url).width(96).height(72).objectFit(ImageFit.Cover)
                  .onClick(() => this.onOpenGallery(index))
              }, (url: string, index: number) => `${index}:${url}`)
            }
          }.scrollable(ScrollDirection.Horizontal).margin({ top: 4 })
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row() {
          if (this.data.thumbnailUrl && this.state === 'content') {
            Image(this.data.thumbnailUrl).width(56).height(56).objectFit(ImageFit.Cover)
              .borderRadius(4).margin({ left: 16, top: 16, bottom: 16 })
              .onClick(() => this.openPage(false))
          }
          Column() {
            Text(this.data.title).fontSize(20).fontFamily('serif').lineHeight(18)
              .fontColor(wikiTheme.primary).maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.data.fromPlaces && this.data.distance) {
              Row({ space: 4 }) {
                Image($r('app.media.location_gradient')).supportSvg2(true).width(16).height(16)
                Text(this.data.distance).fontSize(14).fontColor($r('app.color.green600'))
              }.margin({ top: 6 })
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            .margin({ left: 16, top: 16, bottom: 16 }).padding({ bottom: 4 })
            .onClick(() => { if (this.state === 'content' || this.state === 'offline') this.openPage(false) })
          if (this.state === 'content' || this.state === 'loading' || this.state === 'offline') {
            Image($r('app.media.ic_more_vert_white_24dp')).supportSvg2(true)
              .colorFilter(tintFilter(wikiTheme.secondary)).width(48).height(48).padding(12)
              .onClick(() => { this.vm.menuOpen = !this.vm.menuOpen })
          }
        }.width('100%').constraintSize({ minHeight: 64 })
        Divider().strokeWidth(0.5).color(wikiTheme.border).margin({ left: 16, right: 16 })
        Scroll() {
          Column() {
            if (this.state === 'loading') {
              LoadingProgress().width(48).height(48).color(wikiTheme.progressive)
                .margin({ top: 40, bottom: 40 })
            } else if (this.state === 'content') {
              this.content()
            } else {
              this.errorContent()
            }
            Blank().height(70)
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.width('100%').constraintSize({ maxHeight: 500 }).align(Alignment.TopStart)
        Row() {
          if (this.data.fromPlaces && this.vm.hasSecondary()) {
            Button($r('app.string.link_preview_dialog_read_button')).buttonStyle(ButtonStyleMode.TEXTUAL)
              .fontColor(wikiTheme.progressive).fontSize(14).layoutWeight(1).height(48)
              .padding({ left: 8, right: 8 }).onClick(() => this.openPage(false))
          }
          if (this.vm.hasSecondary()) {
            Button(this.vm.secondaryLabel()).buttonStyle(ButtonStyleMode.TEXTUAL)
              .fontColor(wikiTheme.progressive).fontSize(14).layoutWeight(1).height(48)
              .padding({ left: 8, right: 8 }).onClick(() => {
              if (this.data.fromPlaces) this.openSave()
              else this.openPage(true)
            })
          }
          Button(this.vm.primaryLabel()).buttonStyle(ButtonStyleMode.TEXTUAL)
            .fontColor(wikiTheme.progressive).fontSize(14).layoutWeight(1).height(48)
            .padding({ left: 8, right: 8 }).onClick(() => {
            if (this.state === 'offline') this.openSave()
            else if (this.state === 'error' || this.state === 'missing' || this.state === 'userMissing') this.onDismiss()
            else if (this.data.fromPlaces) this.onShare()
            else this.openPage(false)
          })
        }.width('100%').constraintSize({ minHeight: 48 })
          .backgroundColor(wikiTheme.paper)
      }.width('100%').alignItems(HorizontalAlign.Start)
      if (this.vm.menuOpen) {
        Row() {
          this.overflowMenu()
        }.width('100%').justifyContent(FlexAlign.End).padding({ top: 40, right: 8 })
      }
      Column().width(32).height(4).borderRadius(2)
        .backgroundColor(wikiTheme.placeholder).align(Alignment.Top)
        .margin({ top: 8 }).hitTestBehavior(HitTestMode.None)
    }.width('100%').backgroundColor(wikiTheme.paper)
    .bindSheet(this.childSheet !== '', this.nestedSheet(), {
      showClose: false, backgroundColor: wikiTheme.paper,
      onDisappear: () => { this.childSheet = '' }
    })
  }
}

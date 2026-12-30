import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { ColorMetrics } from '@kit.ArkUI'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { WikiErrorView } from '../configuration/components/WikiErrorView/WikiErrorView'
import { WikipediaAlertDialog } from '../configuration/components/WikipediaAlertDialog/WikipediaAlertDialog'
import { GalleryEditResult, GalleryMedia, GalleryParams } from './model/GalleryPage/GalleryMedia'
import { GalleryPageViewModel } from './viewmodel/GalleryPageViewModel'
import { GallerySlide } from './components/GalleryPage/GallerySlide'
import { LinkPreviewDialog } from '../reader/components/LinkPreviewDialog/LinkPreviewDialog'

@Builder
export function GalleryPageBuilder() {
  GalleryPage()
}

@ComponentV2
export struct GalleryPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: GalleryPageViewModel = new GalleryPageViewModel()
  @Local private controls: boolean = true
  @Local private active: boolean = true
  @Local private locked: boolean = false
  @Local private previewVisible: boolean = false
  @Local private previewTitle: string = ''

  @Builder
  private linkSheet() {
    LinkPreviewDialog({ data: { title: this.previewTitle.replace(/_/g, ' '),
      pageUri: 'https://' + this.vm.language + '.wikipedia.org/wiki/' + this.previewTitle,
      extractHtml: '' }, state: 'content', onDismiss: () => { this.previewVisible = false },
      onOpenPage: (newTab: boolean) => {
        this.previewVisible = false
        this.pathStack.pushPathByName('PagePage', { title: this.previewTitle, newTab: newTab } as RoutePayload)
      } })
  }
  @Local private transitionSrc?: string
  private transitionTimer: number = -1

  aboutToDisappear(): void {
    clearTimeout(this.transitionTimer)
    this.vm.stop()
  }

  private close(): void {
    if (this.vm.resultCode) {
      this.pathStack.pop({ resultCode: this.vm.resultCode })
    } else {
      this.pathStack.pop()
    }
  }

  private openFile(): void {
    const item = this.vm.current()
    this.pathStack.pushPathByName('FilePagePage', {
      title: item.title, displayTitle: item.title, languageCode: this.vm.language,
      allowEdit: this.vm.canEdit(), fromCommons: item.commons ?? false,
      isProtected: item.protectedPage ?? false, thumbUrl: item.thumbUrl,
      fileUrl: item.originalUrl ?? item.videoUrl,
      description: item.description, caption: item.captions?.[this.vm.language],
      artist: item.artist, credit: item.credit,
      license: item.licenseName ?? item.licenseShortName, licenseUrl: item.licenseUrl
    } as RoutePayload)
  }

  private edit(action: string): void {
    const item = this.vm.current()
    if (item.protectedPage) {
      this.locked = true
      return
    }
    const target = action === 'TRANSLATE_CAPTION' ? this.vm.translation() : this.vm.language
    const callback = (info: PopInfo): void => {
      if (info.result) {
        this.vm.edited(info.result as GalleryEditResult, action, target)
      }
    }
    if (action === 'ADD_IMAGE_TAGS') {
      this.pathStack.pushPathByName('SuggestedEditsImageTagEditPage', {
        imageTagPage: JSON.stringify(item.mediaPage ?? item), invokeSource: 'GALLERY_ACTIVITY'
      } as RoutePayload, callback)
    } else {
      const sourceSummary: RoutePayload = { title: item.title, lang: this.vm.language,
        description: this.vm.description(), thumbnailUrl: item.thumbUrl }
      const targetSummary: RoutePayload | null = action === 'TRANSLATE_CAPTION' ?
        { title: item.title, lang: target, thumbnailUrl: item.thumbUrl } : null
      const editArgs: RoutePayload = {
        title: item.title, intentAction: action, invokeSource: 'GALLERY_ACTIVITY',
        sourceSummary: sourceSummary, targetSummary: targetSummary
      }
      this.pathStack.pushPathByName('DescriptionEditPage', editArgs, callback)
    }
  }

  private link(href: string): void {
    let url = href.startsWith('//') ? 'https:' + href : href
    if (/^(https?:\/\/([\w-]+\.)*(wikipedia|wikimedia|wikidata|wiktionary|wikivoyage)\.org)?\/wiki\//i.test(url)) {
      this.previewTitle = url.substring(url.indexOf('/wiki/') + 6)
      // OVERLAY: LinkPreviewDialog
      this.previewVisible = true
      return
    }
    if (url.startsWith('/w/')) {
      url = 'https://' + this.vm.language + '.wikipedia.org' + url
    }
    this.external(url)
  }

  private external(url: string): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    if (/^https?:\/\//i.test(url)) {
      context.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {
        this.toast($r('app.string.error_message_generic'))
      })
    }
  }

  private loadPreview(title: string, entry: Object): void {
    this.previewVisible = false
    this.pathStack.pop({ resultCode: 1, argTitle: title, extraHistoryentry: entry })
  }

  private toast(message: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message: message })
  }

  private share(): void {
    // TODO(data-layer) Share downloaded bitmap with file subject and page URI.
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const item = this.vm.current()
    const url = item.originalUrl ?? (typeof item.thumbUrl === 'string' ? item.thumbUrl :
      'https://commons.wikimedia.org/wiki/' + encodeURIComponent(item.title))
    context.startAbility({ action: 'ohos.want.action.sendData', type: 'text/plain',
      parameters: { 'ability.params.stream': url, 'ability.params.text': url } }).catch(() => {
      this.toast($r('app.string.gallery_share_error'))
    })
  }

  private save(): void {
    // TODO(data-layer) Bind download receiver, write permission and completion feedback.
    if (this.vm.params.downloadState === 'denied') {
      this.toast($r('app.string.gallery_save_image_write_permission_rationale'))
    } else if (this.vm.params.downloadState === 'saved') {
      this.toast($r('app.string.gallery_save_success'))
    } else if (this.vm.params.downloadState === 'loading') {
      this.toast($r('app.string.gallery_save_progress'))
    } else {
      this.toast($r('app.string.err_cannot_save_file'))
    }
  }

  private enabledImage(): boolean {
    return !!this.vm.current().thumbUrl && !this.vm.current().videoUrl && this.vm.loaded.includes(this.vm.index)
  }

  private gradient(): Array<[ResourceColor, number]> {
    const stops: Array<[ResourceColor, number]> = []
    const color = $r('app.color.black_70')
    const alpha = ColorMetrics.resourceColor(color).alpha
    for (let i = 0; i < 8; i++) {
      const x = i / 7
      stops.push([withAlphaOf(color, Math.floor(alpha * x * x * x) / 255), x])
    }
    return stops
  }

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.view_featured_image_card_download') })
        .enabled(this.enabledImage()).onClick(() => this.save())
      MenuItem({ content: $r('app.string.menu_gallery_visit_image_page') })
        .enabled(this.vm.items.length > 0).onClick(() => this.openFile())
    }
  }

  @Builder
  header() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        Row() {
          Image($r('app.media.ic_arrow_back_black_24dp')).supportSvg2(true)
            .colorFilter(tintFilter($r('app.color.white'))).width(56).height(56).padding(16)
            .onClick(() => this.close())
          Blank()
          if (this.vm.items.length) {
            Image($r('app.media.ic_share')).supportSvg2(true).colorFilter(tintFilter($r('app.color.white')))
              .width(48).height(48).padding(12).enabled(this.enabledImage()).opacity(this.enabledImage() ? 1 : 0.38)
              .accessibilityText($r('app.string.gallery_menu_share'))
              .accessibilityDescription($r('app.string.gallery_menu_share')).onClick(() => this.share())
            Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
              .bindMenu(this.menu())
          }
        }.width('100%').height(56).backgroundColor($r('app.color.black_70'))
        if (this.vm.loading) {
          Progress({ value: 0, type: ProgressType.Linear }).style({ strokeWidth: 4, enableScanEffect: true })
            .width('100%').hitTestBehavior(HitTestMode.None)
        }
      }.width('100%').hitTestBehavior(HitTestMode.Transparent)
      Row().width('100%').height(80).linearGradient({ direction: GradientDirection.Top, colors: this.gradient() })
        .hitTestBehavior(HitTestMode.None)
    }.width('100%').translate({ y: this.controls ? 0 : '-100%' }).hitTestBehavior(HitTestMode.Transparent)
  }

  @Builder
  licenseIcon(icon: Resource) {
    Image(icon).supportSvg2(true).colorFilter(tintFilter($r('app.color.gray400'))).width(18).height(18)
  }

  @Builder
  credits() {
    Row() {
      Row({ space: 4 }) {
        this.licenseIcon(this.vm.license() === 'pd' ? $r('app.media.ic_license_pd') :
          this.vm.license() === 'cite' ? $r('app.media.ic_license_cite') : $r('app.media.ic_license_cc'))
        if (this.vm.license() === 'by') {
          this.licenseIcon($r('app.media.ic_license_by'))
          this.licenseIcon($r('app.media.ic_license_sharealike'))
        }
      }.accessibilityText((this.vm.current().licenseShortName || $r('app.string.gallery_fair_use_license')) as string)
      .accessibilityDescription((this.vm.current().licenseShortName || $r('app.string.gallery_fair_use_license')) as string)
      .gesture(GestureGroup(GestureMode.Exclusive,
        LongPressGesture().onAction(() => {
          const uri = this.vm.current().licenseUrl ?? ''
          this.external(uri.startsWith('//') ? 'https:' + uri : uri)
        }),
        TapGesture().onAction(() => this.toast(this.vm.current().licenseShortName ||
          $r('app.string.gallery_fair_use_license')))))
      if (this.vm.current().artist || this.vm.current().credit) {
        Column() {
          HtmlText({ text: this.vm.current().artist || this.vm.current().credit || '', maxLines: 2,
            copyOption: CopyOptions.LocalDevice,
            linkStyle: $r('app.color.gray400'), color: $r('app.color.gray400'),
            linkInteractionListener: (href: string) => this.link(href) })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: 8 })
      } else {
        Text($r('app.string.gallery_uploader_unknown')).fontSize(14).fontColor($r('app.color.gray400'))
          .layoutWeight(1).margin({ left: 8 }).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }.alignItems(VerticalAlign.Top).width('100%').padding(16).backgroundColor($r('app.color.black_70'))
  }

  private cta(): Resource {
    if (this.vm.suggestion() === 'ADD_CAPTION') {
      return $r('app.string.gallery_add_image_caption_button')
    }
    return this.vm.suggestion() === 'ADD_IMAGE_TAGS' ? $r('app.string.suggested_edits_feed_card_add_image_tags') :
      $r('app.string.gallery_add_image_caption_in_language_button', this.vm.languageName(this.vm.translation()))
  }

  @Builder
  footer() {
    Column() {
      Row().width('100%').height(80).linearGradient({ direction: GradientDirection.Bottom, colors: this.gradient() })
        .hitTestBehavior(HitTestMode.None)
      if (this.vm.description()) {
        Row() {
          Scroll() {
            Column() {
              HtmlText({ text: this.vm.description(), color: $r('app.color.gray100'), linkStyle: $r('app.color.gray100'),
                copyOption: CopyOptions.LocalDevice,
                linkInteractionListener: (href: string) => this.link(href) })
            }.alignItems(HorizontalAlign.Start).width('100%')
          }.align(Alignment.TopStart).scrollBar(BarState.On).constraintSize({ maxHeight: 128 }).layoutWeight(1)
          if (this.vm.canEdit()) {
            Image(this.vm.current().protectedPage ? $r('app.media.ic_edit_pencil_locked') :
              $r('app.media.ic_mode_edit_white_24dp')).supportSvg2(true).colorFilter(tintFilter($r('app.color.gray100')))
              .width(36).height(36).padding(6).margin({ top: -6 })
              .accessibilityText($r('app.string.gallery_edit_button_content_description'))
              .accessibilityDescription($r('app.string.gallery_edit_button_content_description'))
              .onClick(() => this.edit('ADD_CAPTION'))
          }
        }.alignItems(VerticalAlign.Top).width('100%').padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.black_70'))
      }
      if (this.vm.suggestion()) {
        Column() {
          Row({ space: 8 }) {
            Image($r('app.media.ic_add_gray_white_24dp')).width(24).height(24)
            Text(this.cta()).fontColor($r('app.color.white')).fontSize(14).fontWeight(FontWeight.Medium)
              .letterSpacing(0.7).flexShrink(1)
          }.padding({ top: 12, bottom: 16 }).onClick(() => this.edit(this.vm.suggestion()))
          Divider().strokeWidth(0.5).color($r('app.color.gray650'))
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.black_70'))
      }
      this.credits()
    }.width('100%').translate({ y: this.controls ? 0 : '100%' }).hitTestBehavior(HitTestMode.Transparent)
  }

  private notification(): Resource {
    if (this.vm.snackbar === 2) {
      return $r('app.string.description_edit_success_se_general_feed_link_snackbar')
    }
    if (this.vm.resultCode === 3) {
      return $r('app.string.description_edit_success_saved_image_tags_snackbar')
    }
    return this.vm.action === 'TRANSLATE_CAPTION' ?
      $r('app.string.description_edit_success_saved_image_caption_in_lang_snackbar', this.vm.languageName(this.vm.target)) :
      $r('app.string.description_edit_success_saved_image_caption_snackbar')
  }

  @Builder
  snackbar() {
    Row() {
      Text(this.notification()).layoutWeight(1).fontSize(14).fontColor($r('app.color.white'))
      if (this.vm.snackbar === 2) {
        Text($r('app.string.suggested_edits_tasks_onboarding_get_started')).fontColor($r('app.color.gray100'))
          .onClick(() => {
            this.vm.advance()
            this.pathStack.pushPathByName('SuggestionsPage', { intentAction: this.vm.action } as RoutePayload)
          })
      } else if (this.vm.resultCode === 3) {
        Text($r('app.string.suggested_edits_article_cta_snackbar_action')).fontColor($r('app.color.gray100'))
          .onClick(() => {
            this.vm.advance()
            this.openFile()
          })
      }
    }.width('100%').padding(16).backgroundColor($r('app.color.gray650'))
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        if (this.vm.error) {
          WikiErrorView({ errorType: this.vm.error, iconColor: $r('app.color.gray300'),
            errorTextColor: $r('app.color.gray300'), retryForGenericError: true,
            retryClickListener: () => this.vm.load(), backClickListener: () => this.close() })
        } else {
          Swiper() {
            ForEach(this.vm.items, (item: GalleryMedia, i: number) => {
              GallerySlide({ source: this.vm.source(item), videoUrl: item.videoUrl ?? '',
                active: this.active && i === this.vm.index,
                onLoaded: () => {
                  this.vm.ready(i)
                  if (this.transitionSrc && this.vm.index === i) {
                    this.transitionTimer = setTimeout(() => { this.transitionSrc = undefined }, 250)
                  }
                },
                onFailed: () => {
                  if (i === this.vm.index) {
                    this.vm.error = 'generic'
                  }
                },
                toggle: () => this.getUIContext().animateTo({ duration: 200 }, () => {
                  this.controls = !this.controls
                })
              })
            }, (item: GalleryMedia, i: number) => this.vm.revision + ':' + i + ':' + item.title + ':' +
              JSON.stringify(this.vm.source(item)) + ':' + item.videoUrl)
          }.width('100%').height('100%').index(this.vm.index).loop(false).indicator(false).cachedCount(2)
          .onChange((position: number) => {
            this.transitionSrc = undefined
            this.vm.change(position)
          })
          if (this.transitionSrc) {
            Image(this.transitionSrc).width('100%').height('100%').objectFit(ImageFit.Contain)
              .hitTestBehavior(HitTestMode.None)
          }
          Column() {
            this.header()
            Blank().hitTestBehavior(HitTestMode.None)
            if (!this.vm.current().metadataMissing) {
              this.footer()
            }
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
          if (this.vm.snackbar) {
            this.snackbar()
          }
          if (this.locked) {
            Stack() {
              WikipediaAlertDialog({ title: $r('app.string.page_protected_can_not_edit_title'),
                message: $r('app.string.page_protected_can_not_edit'),
                confirmButtonText: $r('app.string.protected_page_warning_dialog_ok_button_text'),
                onConfirmButtonClick: () => { this.locked = false } })
            }.width('100%').height('100%').padding(24).backgroundColor($r('app.color.black_70'))
          }
        }
      }.width('100%').height('100%').clip(true)
      .bindSheet(this.previewVisible, this.linkSheet(), {
        showClose: false, backgroundColor: wikiTheme.paper,
        onDisappear: () => { this.previewVisible = false }
      })
    }.hideTitleBar(true).backgroundColor($r('app.color.black'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const params = (ctx.pathInfo.param as GalleryParams) ?? {}
      this.controls = params.controlsShowing ?? true
      this.transitionSrc = params.transitionSrc
      this.vm.init(params)
    })
    .onShown(() => { this.active = true })
    .onHidden(() => { this.active = false })
    .onBackPressed(() => {
      if (!this.locked) {
        this.close()
      }
      return true
    })
  }
}

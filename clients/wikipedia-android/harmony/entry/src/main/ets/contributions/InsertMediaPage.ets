import { RoutePayload } from '../launch/RoutePayload'
import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { withAlphaOf } from '../configuration/ThemeColor'
import { InsertMediaPageViewModel } from './viewmodel/InsertMediaPageViewModel'
import { InsertMediaImage, InsertMediaResult } from './model/InsertMediaPage/InsertMediaImage'
import { ImagePreviewDialog } from '../media/components/ImagePreviewDialog/ImagePreviewDialog'

interface PopStatus extends InsertMediaResult { resultCode: number }


interface InsertMediaArgs {
  searchQuery?: string
  pageTitle?: string
  invokeSource?: string
  imageTitle?: string
  resultImageCaption?: string
  resultImageAlt?: string
  resultImageType?: string
  resultImagePos?: string
  resultImageSize?: string
}

@Builder
export function InsertMediaPageBuilder() {
  InsertMediaPage()
}

@ComponentV2
export struct InsertMediaPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: InsertMediaPageViewModel = new InsertMediaPageViewModel()
  @Local sheet: string = ''
  @Local preview: boolean = false

  private back(): void {
    if (this.sheet) { this.closeSheet(); return }
    if (this.vm.screen === 'advanced') { this.vm.screen = 'settings'; return }
    if (this.vm.screen === 'settings') {
      if (this.vm.invokeSource === 'EDIT_ADD_IMAGE') { this.pathStack.pop(); return }
      this.vm.screen = 'search'
      return
    }
    this.pathStack.pop()
  }

  private closeSheet(): void {
    if (this.sheet === 'size') { this.vm.saveCustomSize() }
    this.sheet = ''
  }

  private openHelp(resource: Resource): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    const url = context.resourceManager.getStringSync(resource.id)
    context.openLink(url).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: url })
    })
  }

  private continue(): void {
    if (this.vm.screen === 'search') {
      if (this.vm.selected) { this.vm.screen = 'settings' }
    } else if (this.vm.screen === 'advanced') {
      this.vm.screen = 'settings'
    } else {
      const result: InsertMediaResult | undefined = this.vm.result()
      if (result) { this.pathStack.pop({ resultCode: 100, extraImageTitle: result.extraImageTitle, resultImageCaption: result.resultImageCaption, resultImageAlt: result.resultImageAlt, resultImageType: result.resultImageType, resultImagePos: result.resultImagePos, resultImageSize: result.resultImageSize } as PopStatus) }
    }
  }

  private title(): ResourceStr {
    if (this.vm.screen === 'advanced') { return $r('app.string.insert_media_advanced_settings') }
    if (this.vm.screen === 'settings') { return $r('app.string.insert_media_settings') }
    return $r('app.string.insert_media_title')
  }

  private actionTitle(): ResourceStr {
    if (this.vm.screen === 'advanced') { return $r('app.string.article_menu_bar_save_button') }
    if (this.vm.screen === 'settings') {
      return this.vm.invokeSource === 'EDIT_ADD_IMAGE' ? $r('app.string.onboarding_continue') :
        $r('app.string.insert_media_insert_button')
    }
    return $r('app.string.edit_next')
  }

  private actionEnabled(): boolean {
    if (this.vm.screen === 'search') { return this.vm.selected !== undefined }
    if (this.vm.screen === 'settings') { return this.vm.caption.trim().length > 0 && this.vm.alt.trim().length > 0 }
    return true
  }

  @Builder
  private renderToolbar() {
    Row() {
      Text('‹')
        .fontSize(32)
        .fontColor(wikiTheme.primary)
        .width(48)
        .textAlign(TextAlign.Center)
        .onClick(() => this.back())
      Text(this.title())
        .fontSize(20)
        .fontWeight(FontWeight.Medium)
        .fontColor(wikiTheme.primary)
        .layoutWeight(1)
      Text(this.actionTitle())
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.actionEnabled() ? wikiTheme.progressive : wikiTheme.placeholder)
        .padding({ left: 12, right: 16, top: 16, bottom: 16 })
        .onClick(() => this.continue())
    }
    .height(56)
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .backgroundColor(wikiTheme.paper)
  }

  @Builder
  private searchScreen() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.vm.selected) {
          Column() {
            if (this.vm.selected.thumbnail) {
              Image(this.vm.selected.thumbnail).objectFit(ImageFit.Contain).width('100%').height(180)
            } else {
              Image($r('app.media.ic_image_tags_onboarding_light')).objectFit(ImageFit.Contain).height(80)
            }
          }
          .width('100%')
          .height(180)
          .justifyContent(FlexAlign.Center)
          .onClick(() => this.pathStack.pushPathByName('FilePagePage', { pageTitle: this.vm.selected?.title } as RoutePayload))
          Column() {
            Blank().layoutWeight(1)
            Row() {
              Image($r('app.media.ic_crop_free_24'))
                .width(24).height(24).padding(4)
                .supportSvg2(true).colorFilter(tintFilter(Color.White))
                .margin({ right: 8, bottom: 4 })
            }.width('100%').justifyContent(FlexAlign.End)
          }.width('100%').height('100%').hitTestBehavior(HitTestMode.Transparent)
        } else {
          Column() {
            Image($r('app.media.ic_image_tags_onboarding_light')).objectFit(ImageFit.Contain).height(80)
              .margin({ top: 16 })
            Text($r('app.string.insert_media_search_description')).fontSize(16).fontColor(wikiTheme.primary)
              .margin({ top: 16, bottom: 16 })
          }
          .width('100%')
          .height(180)
          .alignItems(HorizontalAlign.Center)
        }
      }
      .width('100%')
      .height(180)
      .backgroundColor(wikiTheme.background)
      Column() {
        Row() {
          Image($r('app.media.ic_search_white_24dp'))
            .width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
          if (this.vm.searchEditing) {
            TextInput({ text: this.vm.query, placeholder: $r('app.string.insert_media_search_hint') })
              .layoutWeight(1)
              .fontColor(wikiTheme.primary)
              .backgroundColor(Color.Transparent)
              .onChange((value: string) => this.vm.changeQuery(value))
          } else {
            Text(this.vm.query || $r('app.string.insert_media_search_hint'))
              .layoutWeight(1).fontColor(wikiTheme.secondary)
          }
        }
        .height(48)
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .borderRadius(22)
        .backgroundColor(wikiTheme.paper)
        .onClick(() => { this.vm.searchEditing = true })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16 })
      if (this.vm.loading) {
        Progress({ value: 25, total: 100, type: ProgressType.Linear }).width('100%')
      }
      if (!this.vm.loading && this.vm.images.length === 0) {
        Text($r('app.string.search_no_results_found'))
          .fontColor(wikiTheme.secondary)
          .margin({ top: 32 })
      }
      Grid() {
        ForEach(this.vm.images, (image: InsertMediaImage) => {
          GridItem() {
            Stack({ alignContent: Alignment.TopStart }) {
              Column() {
                Image(image.thumbnail).objectFit(ImageFit.Cover).width('100%').height(100)
                Text(image.description || image.title)
                  .fontSize(12).fontColor(wikiTheme.secondary).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 16 })
              }
              .padding(16)
              .alignItems(HorizontalAlign.Start)
              if (this.vm.selected?.title === image.title) {
                Image($r('app.media.ic_check_circle_black_24dp'))
                  .width(24).height(24).margin(3)
                  .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
              }
            }
            .onClick(() => this.vm.choose(image))
          }
        }, (image: InsertMediaImage) => image.title + image.description + image.thumbnail)
      }
      .columnsTemplate('1fr 1fr 1fr')
      .layoutWeight(1)
      .width('100%')
      .onReachEnd(() => { void this.vm.loadMore() })
    }
    .height('100%')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private settingsScreen() {
    Scroll() {
      Column() {
        Row() {
          Column() {
            Text($r('app.string.insert_media_settings_uploaded_image'))
              .fontColor(wikiTheme.progressive).fontWeight(FontWeight.Medium)
            Text(this.vm.selected?.description || this.vm.selected?.title || '')
              .fontColor(wikiTheme.secondary).maxLines(2)
              .margin({ top: 6, bottom: 8 })
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          if (this.vm.selected?.thumbnail) {
            Image(this.vm.selected?.thumbnail).objectFit(ImageFit.Cover).width(72).height(72)
          }
        }
        .padding(16)
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .borderRadius(16)
        .backgroundColor(wikiTheme.background)
        .onClick(() => { this.preview = true }) // OVERLAY: ImagePreviewDialog
        Text($r('app.string.insert_media_settings_caption')).fontColor(wikiTheme.secondary).margin({ top: 16 })
        Row() {
          TextArea({ text: this.vm.caption, placeholder: $r('app.string.insert_media_settings_caption') })
            .layoutWeight(1).fontSize(16).fontColor(wikiTheme.primary)
            .onChange((value: string) => { this.vm.caption = value })
          Image($r('app.media.ic_mic_black_24dp')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
            .onClick(() => this.getUIContext().getPromptAction()
              .showToast({ message: $r('app.string.error_voice_search_not_available') }))
        }.width('100%').justifyContent(FlexAlign.Start)
        Text($r('app.string.insert_media_settings_caption_description'))
          .fontSize(12).fontColor(wikiTheme.secondary)
          .onClick(() => this.openHelp($r('app.string.image_captions_style_url')))
        Text($r('app.string.insert_media_settings_alternative_text')).fontColor(wikiTheme.secondary).margin({ top: 16 })
        Row() {
          TextArea({ text: this.vm.alt, placeholder: $r('app.string.insert_media_settings_alternative_text') })
            .layoutWeight(1).fontSize(16).fontColor(wikiTheme.primary)
            .onChange((value: string) => { this.vm.alt = value })
          Image($r('app.media.ic_mic_black_24dp')).width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
            .onClick(() => this.getUIContext().getPromptAction()
              .showToast({ message: $r('app.string.error_voice_search_not_available') }))
        }.width('100%').justifyContent(FlexAlign.Start)
        Text($r('app.string.insert_media_settings_alternative_text_description'))
          .fontSize(12).fontColor(wikiTheme.secondary)
          .onClick(() => this.openHelp($r('app.string.image_alt_text_style_url')))
        Text($r('app.string.insert_media_advanced_settings'))
          .fontColor(wikiTheme.progressive).fontWeight(FontWeight.Medium)
          .padding(16).margin({ top: 16, bottom: 32 })
          .onClick(() => { this.vm.screen = 'advanced' })
      }
      .width('100%')
      .padding(16)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .align(Alignment.TopStart)
  }

  @Builder
  private advancedRow(which: string) {
    Row() {
      Text(which === 'position' ? $r('app.string.insert_media_advanced_settings_image_position') :
        which === 'type' ? $r('app.string.insert_media_advanced_settings_image_type') :
          $r('app.string.insert_media_advanced_settings_image_size'))
        .layoutWeight(7).fontColor(wikiTheme.primary)
      Text(which === 'position' ? this.positionLabel() : which === 'type' ? this.typeLabel() :
        this.vm.imageSize === '220x124' ? $r('app.string.insert_media_advanced_settings_image_size_default') :
          $r('app.string.insert_media_advanced_settings_image_size_custom'))
        .layoutWeight(3).textAlign(TextAlign.End)
        .fontColor(which === 'position' && this.vm.imagePosition === 'img_none' ? wikiTheme.placeholder :
          wikiTheme.progressive)
        .fontWeight(FontWeight.Medium).padding({ top: 16, bottom: 16 })
    }
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .onClick(() => { if (which !== 'position' || this.vm.imagePosition !== 'img_none') { this.sheet = which } })
  }

  private positionLabel(): ResourceStr {
    if (this.vm.imagePosition === 'img_left') { return $r('app.string.insert_media_advanced_settings_image_position_left') }
    if (this.vm.imagePosition === 'img_center') { return $r('app.string.insert_media_advanced_settings_image_position_center') }
    if (this.vm.imagePosition === 'img_none') { return $r('app.string.insert_media_advanced_settings_image_position_none') }
    return $r('app.string.insert_media_advanced_settings_image_position_right')
  }

  private typeLabel(): ResourceStr {
    if (this.vm.imageType === 'img_framed') { return $r('app.string.insert_media_advanced_settings_image_type_frame') }
    if (this.vm.imageType === 'img_frameless') { return $r('app.string.insert_media_advanced_settings_image_type_frameless') }
    if (this.vm.imageType === 'basic') { return $r('app.string.insert_media_advanced_settings_image_type_basic') }
    return $r('app.string.insert_media_advanced_settings_image_type_thumbnail')
  }

  @Builder
  private advancedScreen() {
    Scroll() {
      Column() {
        Row() {
          Text($r('app.string.insert_media_advanced_settings_wrap_image'))
            .layoutWeight(1).fontColor(wikiTheme.primary)
          Toggle({ type: ToggleType.Switch, isOn: this.vm.imagePosition !== 'img_none' })
            .onChange((enabled: boolean) => this.vm.setWrapping(enabled))
        }
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .margin({ bottom: 8 })
        Divider().color(wikiTheme.border).strokeWidth(0.5)
        this.advancedRow('position')
        Divider().color(wikiTheme.border).strokeWidth(0.5)
        this.advancedRow('type')
        Divider().color(wikiTheme.border).strokeWidth(0.5)
        this.advancedRow('size')
      }
      .padding({ left: 16, right: 16 })
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%').align(Alignment.TopStart)
  }

  @Builder
  private option(value: string, label: ResourceStr, kind: string) {
    Row() {
      Text(label).layoutWeight(1).fontColor(wikiTheme.primary)
        .fontWeight((kind === 'position' ? this.vm.imagePosition : this.vm.imageType) === value ?
          FontWeight.Bold : FontWeight.Normal)
      if ((kind === 'position' ? this.vm.imagePosition : this.vm.imageType) === value) {
        Image($r('app.media.ic_check_black_24dp')).width(24).height(24)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
      }
    }
    .padding({ left: 16, right: 16, top: 16, bottom: 16 })
    .width('100%')
    .justifyContent(FlexAlign.Start)
    .onClick(() => {
      if (kind === 'position') { this.vm.imagePosition = value } else { this.vm.imageType = value }
      this.sheet = ''
    })
  }

  @Builder
  private sheetContent() {
    Column() {
      if (this.sheet === 'position') {
        Text($r('app.string.insert_media_advanced_settings_image_position')).fontSize(14)
          .fontWeight(FontWeight.Medium).width('100%').padding(16).backgroundColor(wikiTheme.border)
        this.option('img_right', $r('app.string.insert_media_advanced_settings_image_position_right'), 'position')
        this.option('img_center', $r('app.string.insert_media_advanced_settings_image_position_center'), 'position')
        this.option('img_left', $r('app.string.insert_media_advanced_settings_image_position_left'), 'position')
      } else if (this.sheet === 'type') {
        Text($r('app.string.insert_media_advanced_settings_image_type')).fontSize(14)
          .fontWeight(FontWeight.Medium).width('100%').padding(16).backgroundColor(wikiTheme.border)
        this.option('img_thumbnail', $r('app.string.insert_media_advanced_settings_image_type_thumbnail'), 'type')
        this.option('img_framed', $r('app.string.insert_media_advanced_settings_image_type_frame'), 'type')
        this.option('img_frameless', $r('app.string.insert_media_advanced_settings_image_type_frameless'), 'type')
        this.option('basic', $r('app.string.insert_media_advanced_settings_image_type_basic'), 'type')
        Text($r('app.string.insert_media_advanced_settings_image_type_tip'))
          .fontSize(12).fontColor(wikiTheme.secondary).margin(16)
      } else if (this.sheet === 'size') {
        Text($r('app.string.insert_media_advanced_settings_image_size')).fontSize(14)
          .fontWeight(FontWeight.Medium).width('100%').padding(16).backgroundColor(wikiTheme.border)
        Row() {
          Text($r('app.string.insert_media_advanced_settings_image_size_custom')).layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.vm.customSize })
            .onChange((enabled: boolean) => this.vm.setCustomSize(enabled))
        }.padding(16).width('100%')
          .justifyContent(FlexAlign.Start)
        Row() {
          TextInput({ text: this.vm.customWidth,
            placeholder: $r('app.string.insert_media_advanced_settings_image_size_custom_width') })
            .layoutWeight(1).type(InputType.Number).enabled(this.vm.customSize)
            .onChange((value: string) => { this.vm.customWidth = value })
          TextInput({ text: this.vm.customHeight,
            placeholder: $r('app.string.insert_media_advanced_settings_image_size_custom_height') })
            .layoutWeight(1).type(InputType.Number).enabled(this.vm.customSize)
            .margin({ left: 4 })
            .onChange((value: string) => { this.vm.customHeight = value })
        }.padding({ left: 16, right: 16, bottom: 16 }).width('100%').justifyContent(FlexAlign.Start)
      }
    }
    .width('100%')
    .backgroundColor(wikiTheme.paper)
    .borderRadius({ topLeft: 16, topRight: 16 })
  }

  @Builder
  previewContent() {
    ImagePreviewDialog({ summary: {
      title: this.vm.selected?.title ?? '', displayTitle: this.vm.selected?.title ?? '', lang: 'en',
      description: this.vm.selected?.description, thumbnailUrl: this.vm.selected?.thumbnail
    }, previewState: 'success', onDismiss: () => { this.preview = false } })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.renderToolbar()
          if (this.vm.screen === 'search') { this.searchScreen() }
          else if (this.vm.screen === 'settings') { this.settingsScreen() }
          else { this.advancedScreen() }
        }
        .width('100%')
        .height('100%')
        if (this.sheet) {
          Column() {
            Blank().layoutWeight(1).width('100%').onClick(() => this.closeSheet())
            this.sheetContent()
          }
          .width('100%').height('100%')
          .backgroundColor(withAlphaOf(wikiTheme.primary, 0.4))
        }
      }
      .width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .bindSheet(this.preview, this.previewContent(),
      { height: 280, detents: [280, SheetSize.LARGE], dragBar: true, showClose: false,
        backgroundColor: wikiTheme.paper, onDisappear: () => { this.preview = false } })
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack
      this.vm.initialize((context.pathInfo.param ?? {}) as Record<string, string>)
    })
    .onBackPressed(() => {
      if (this.sheet || this.vm.screen !== 'search' || this.vm.searchEditing) {
        this.back()
        return true
      }
      return false
    })
  }
}

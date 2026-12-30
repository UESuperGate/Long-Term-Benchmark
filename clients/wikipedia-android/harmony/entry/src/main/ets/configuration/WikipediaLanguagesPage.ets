import { wikiTheme } from './WikiTheme'
import { tintFilter } from './IconTint'
import { withAlphaOf } from './ThemeColor'
import { SectionHeader } from './components/SectionHeader/SectionHeader'
import { WikipediaAlertDialog } from './components/WikipediaAlertDialog/WikipediaAlertDialog'
import { WikipediaLanguagesPageViewModel } from './viewmodel/WikipediaLanguagesPageViewModel'
import { common } from '@kit.AbilityKit'

@Builder
export function WikipediaLanguagesPageBuilder() {
  WikipediaLanguagesPage()
}

@ComponentV2
export struct WikipediaLanguagesPage {
  @Local vm: WikipediaLanguagesPageViewModel = new WikipediaLanguagesPageViewModel()

  @Builder
  renderToolbar() {
    Row() {
      Image(this.vm.editing ? $r('app.media.ic_close_black_24dp') : $r('app.media.ic_arrow_back_black_24dp'))
        .width(56).height(56).padding(16).supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .matchTextDirection(!this.vm.editing)
        .onClick(() => this.vm.back())
      Text(this.vm.editing ? $r('app.string.wikipedia_languages_remove_action_mode_title') :
        $r('app.string.wikipedia_languages_title'))
        .fontSize(22).fontColor(wikiTheme.primary).layoutWeight(1).padding({ left: 16, right: 16 })
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.vm.editing) {
        Image($r('app.media.ic_delete_white_24dp')).width(48).height(48).padding(12)
          .accessibilityDescription($r('app.string.delete_selected_items'))
          .accessibilityText($r('app.string.delete_selected_items'))
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .onClick(() => { this.vm.dialog = this.vm.selected.length > 0 })
      } else if (this.vm.list.codes.length > 1) {
        Image($r('app.media.ic_more_vert_white_24dp')).width(48).height(48).padding(12)
          .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
          .bindMenu([{ value: $r('app.string.wikipedia_languages_remove_text'),
            action: () => { this.vm.editing = true } }])
      }
    }.width('100%').height(56).backgroundColor(wikiTheme.paper)
  }

  @Builder
  language(code: string, index: number) {
    Row() {
      if (this.vm.editing) {
        Checkbox().shape(CheckBoxShape.ROUNDED_SQUARE).width(18).height(18)
          .margin({ left: 29, right: 7 }).selectedColor(wikiTheme.progressive)
          .select(this.vm.selected.includes(code))
          .onChange((checked: boolean) => {
            if (checked !== this.vm.selected.includes(code)) {
              this.vm.toggle(code)
            }
          })
      } else {
        Text((index + 1).toString()).width(48).margin({ left: 6 }).textAlign(TextAlign.Center)
          .fontWeight(FontWeight.Medium).fontSize(14).fontColor(wikiTheme.placeholder)
      }
      Stack({ alignContent: Alignment.Center }) {
        Text(code.toUpperCase().split('-').join('-\n')).width(21).height(20)
          .textAlign(TextAlign.Center).fontWeight(FontWeight.Bold).fontColor(wikiTheme.placeholder)
          .minFontSize(1).maxFontSize(10).maxLines(3)
          .border({ radius: 4, width: 1.5, color: wikiTheme.placeholder })
      }.width(24).height(24).margin({ left: 14 })
      Text(this.vm.list.title(code)).layoutWeight(1).padding({ left: 8, right: 8, top: 4, bottom: 4 })
        .fontSize(16).lineHeight(24).fontColor(wikiTheme.primary)
      if (!this.vm.editing && this.vm.list.codes.length > 1) {
        Image($r('app.media.ic_draggable')).supportSvg2(true).colorFilter(tintFilter(wikiTheme.placeholder))
          .width(56).height(48).padding({ left: 16, right: 16, top: 12, bottom: 12 }).draggable(false)
          .gesture(PanGesture({ direction: PanDirection.Vertical, distance: 1 })
            .onActionStart(() => { this.vm.dragging = index })
            .onActionUpdate((event: GestureEvent) => { this.vm.offset = event.offsetY })
            .onActionEnd(() => this.vm.finishDrag())
            .onActionCancel(() => this.vm.finishDrag()))
      }
    }
    .alignItems(VerticalAlign.Center).constraintSize({ minHeight: 48 }).width('100%')
    .backgroundColor(this.vm.selected.includes(code) ? wikiTheme.background : wikiTheme.paper)
    .gesture(GestureGroup(GestureMode.Exclusive,
      TapGesture().onAction(() => this.vm.click(code)),
      LongPressGesture().onAction(() => this.vm.toggle(code))))
    .onMouse((event: MouseEvent) => {
      if (event.button === MouseButton.Right && event.action === MouseAction.Press) {
        this.vm.toggle(code)
      }
    })
  }

  @Builder
  removeDialog() {
    Stack({ alignContent: Alignment.Center }) {
      Column().width('100%').height('100%').backgroundColor(withAlphaOf(Color.Black, 0.32))
        .onClick(() => { this.vm.dialog = false })
      Row() {
        WikipediaAlertDialog({
        title: this.vm.selected.length === this.vm.list.codes.length ? $r('app.string.wikipedia_languages_remove_warning_dialog_title') :
          $r('app.plural.wikipedia_languages_remove_dialog_title', this.vm.selected.length),
        message: this.vm.selected.length === this.vm.list.codes.length ? $r('app.string.wikipedia_languages_remove_warning_dialog_content') :
          $r('app.string.wikipedia_languages_remove_dialog_content'),
        confirmButtonText: this.vm.selected.length === this.vm.list.codes.length ? $r('app.string.remove_all_language_warning_dialog_ok_button_text') :
          $r('app.string.remove_language_dialog_ok_button_text'),
        dismissButtonText: this.vm.selected.length === this.vm.list.codes.length ? undefined : $r('app.string.remove_language_dialog_cancel_button_text'),
        onDismissRequest: () => { this.vm.dialog = false },
        onConfirmButtonClick: () => this.vm.confirm()
        })
      }.width('100%').padding({ left: 24, right: 24 }).justifyContent(FlexAlign.Center)
    }.width('100%').height('100%')
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.renderToolbar()
          List() {
            ListItem() {
              SectionHeader({ text: $r('app.string.wikipedia_languages_your_languages_text') })
            }
            ForEach(this.vm.list.codes, (code: string, index: number) => {
              ListItem() {
                this.language(code, index)
              }.translate({ y: this.vm.shift(index) }).zIndex(this.vm.dragging === index ? 1 : 0)
            }, (code: string, index: number) => code + ':' + index)
            if (!this.vm.editing) {
              ListItem() {
                Row() {
                  Image($r('app.media.ic_add_gray_white_24dp')).width(24).height(24)
                    .margin({ left: 18, right: 12 }).supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
                  Text($r('app.string.wikipedia_languages_add_language_text')).layoutWeight(1).padding(16)
                    .fontWeight(FontWeight.Medium).fontSize(16).lineHeight(24).fontColor(wikiTheme.progressive)
                }.width('100%').onClick(() => this.vm.addLanguage())
              }
            }
          }.layoutWeight(1).width('100%').scrollBar(BarState.Auto)
        }.width('100%').height('100%')
        if (this.vm.dialog) {
          this.removeDialog()
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((ctx: NavDestinationContext) => this.vm.ready(ctx,
      this.getUIContext().getHostContext() as common.UIAbilityContext))
    .onBackPressed(() => {
      this.vm.back()
      return true
    })
  }
}

import { common } from '@kit.AbilityKit'
import { wikiTheme } from '../configuration/WikiTheme'
import { tintFilter } from '../configuration/IconTint'
import { HtmlText } from '../configuration/components/HtmlText/HtmlText'
import { TemplateItem, TemplateParameter } from './model/TemplatesSearchPage/TemplateItem'
import { TemplatesSearchPageViewModel } from './viewmodel/TemplatesSearchPageViewModel'

@Builder
export function TemplatesSearchPageBuilder() {
  TemplatesSearchPage()
}

@ComponentV2
export struct TemplatesSearchPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: TemplatesSearchPageViewModel = new TemplatesSearchPageViewModel()

  private back(): void {
    if (!this.vm.back()) { this.pathStack.pop() }
  }

  private insert(): void {
    if (this.vm.canInsert()) {
      this.vm.remember()
      this.pathStack.pop({ resultCode: 100, resultWikiText: this.vm.wikiText() })
    }
  }

  private str(resource: Resource, ...args: string[]): string {
    return this.getUIContext().getHostContext()!.resourceManager.getStringSync(resource.id, ...args)
  }

  private openExternal(uri: string): void {
    if (!uri) { return }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext
    context.startAbility({ action: 'ohos.want.action.viewData', uri: uri }).catch(() => {
      console.warn('No browser for template documentation')
    })
  }

  @Builder
  private renderToolbar() {
    Row() {
      Image($r('app.media.ic_arrow_back_black_24dp'))
        .width(48).height(48).padding(12)
        .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
        .onClick(() => this.back())
      if (this.vm.showingTemplate) {
        Blank().layoutWeight(1)
        Text($r('app.string.templates_insert_button'))
          .fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor(this.vm.canInsert() ? wikiTheme.progressive : wikiTheme.inactive)
          .padding({ left: 16, right: 16, top: 16, bottom: 16 })
          .enabled(this.vm.canInsert())
          .onClick(() => this.insert())
      } else {
        TextInput({ text: this.vm.query, placeholder: $r('app.string.templates_search_hint') })
          .layoutWeight(1)
          .height(48)
          .fontSize(16)
          .fontColor(wikiTheme.primary)
          .placeholderColor(wikiTheme.secondary)
          .backgroundColor(Color.Transparent)
          .onChange((value: string) => this.vm.setQuery(value))
        if (this.vm.query) {
          Image($r('app.media.ic_close_black_24dp'))
            .width(48).height(48).padding(12)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .onClick(() => this.vm.setQuery(''))
        }
      }
    }
    .width('100%')
    .height(56)
    .backgroundColor(wikiTheme.paper)
  }

  @Builder
  private result(item: TemplateItem) {
    Column() {
      Text(item.displayTitle)
        .fontSize(16)
        .fontWeight(this.vm.query ? FontWeight.Normal : FontWeight.Bold)
        .fontColor(wikiTheme.primary)
        .width('100%')
      if (item.description) {
        Text(item.description)
          .fontSize(14)
          .fontColor(wikiTheme.secondary)
          .width('100%')
          .margin({ top: 4 })
      }
    }
    .width('100%')
    .padding(16)
    .alignItems(HorizontalAlign.Start)
    .onClick(() => this.vm.select(item))
  }

  @Builder
  private searchScreen() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (this.vm.results.length > 0) {
        List() {
          ForEach(this.vm.results, (item: TemplateItem) => {
            ListItem() { this.result(item) }
          }, (item: TemplateItem) => item.title + item.description + this.vm.query)
        }
        .width('100%').height('100%')
        .onReachEnd(() => { void this.vm.loadMore() })
      } else if (!this.vm.loading && !this.vm.error) {
        Text($r('app.string.search_no_results_found'))
          .fontSize(16)
          .fontColor(wikiTheme.secondary)
          .align(Alignment.Top)
          .margin({ top: 32 })
      }
      if (this.vm.error) {
        Text($r('app.string.error_unknown'))
          .fontSize(16).fontColor(wikiTheme.secondary)
          .align(Alignment.Top).margin({ top: 32 })
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  private parameter(param: TemplateParameter) {
    Column() {
      TextInput({ text: param.value, placeholder: param.required ? param.label :
        param.suggested ? $r('app.string.templates_param_suggested_hint', param.label) :
          $r('app.string.templates_param_optional_hint', param.label) })
        .fontSize(16)
        .fontColor(wikiTheme.primary)
        .backgroundColor(wikiTheme.paper)
        .onChange((value: string) => this.vm.changeParam(param.key, value))
      if (param.suggestedValue) {
        Text($r('app.string.templates_param_suggested_value', param.suggestedValue))
          .fontSize(12).fontColor(wikiTheme.placeholder).width('100%')
      }
      if (param.description) {
        Text(param.description)
          .fontSize(12).fontColor(wikiTheme.secondary).width('100%')
      }
    }
    .width('100%')
    .margin({ bottom: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private detailScreen() {
    Scroll() {
      Column() {
        Row() {
          Image($r('app.media.ic_puzzle'))
            .width(24).height(24)
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.primary))
            .margin({ right: 8 })
          Text(this.vm.selected?.displayTitle || '')
            .fontSize(24).fontWeight(FontWeight.Bold)
            .fontColor(wikiTheme.primary)
        }
        .width('100%')
        if (this.vm.templateDescription) {
          Text(this.vm.templateDescription)
            .fontSize(16).fontColor(wikiTheme.secondary)
            .width('100%').margin({ top: 4 })
          Text($r('app.string.templates_description_incomplete'))
            .fontSize(16).fontColor(wikiTheme.secondary)
            .fontStyle(FontStyle.Italic).width('100%')
        } else {
          Text($r('app.string.templates_description_empty', this.vm.selected?.displayTitle || ''))
            .fontSize(16).fontColor(wikiTheme.secondary)
            .width('100%').margin({ top: 4 })
        }
        if (this.vm.missingData) {
          HtmlText({
            text: this.str($r('app.string.templates_description_missing_data'),
              this.str($r('app.string.template_parameters_url')),
              this.str($r('app.string.autogenerated_parameters_url'))),
            color: wikiTheme.primary,
            linkInteractionListener: (uri: string) => this.openExternal(uri)
          })
            .width('100%')
            .padding(16)
            .backgroundColor(wikiTheme.background)
            .margin({ top: 8 })
        }
        Row() {
          Text($r('app.string.templates_learn_more_link'))
            .fontSize(16).fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.progressive)
          Image($r('app.media.ic_open_in_new_black_24px'))
            .width(24).height(24).margin({ left: 8 })
            .supportSvg2(true).colorFilter(tintFilter(wikiTheme.progressive))
        }
        .padding({ left: 0, right: 8, top: 8, bottom: 8 })
        .margin({ top: 4 })
        .onClick(() => this.openExternal(this.vm.selected?.uri || ''))
        Column() {
          ForEach(this.vm.params, (param: TemplateParameter) => {
            this.parameter(param)
          }, (param: TemplateParameter) => param.key + param.label + param.description +
            param.required.toString() + param.suggested.toString() + param.suggestedValue + param.value)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .margin({ top: 16 })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%').align(Alignment.TopStart)
  }

  build() {
    NavDestination() {
      Column() {
        this.renderToolbar()
        if (this.vm.loading && !this.vm.showingTemplate) {
          Progress({ value: 0, total: 100, type: ProgressType.Linear })
            .width('100%').color(wikiTheme.progressive)
            .style({ strokeWidth: 4 })
        }
        if (this.vm.showingTemplate) { this.detailScreen() }
        else { this.searchScreen() }
      }
      .width('100%').height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack
      const params = (context.pathInfo.param ?? {}) as Record<string, string>
      this.vm.initialize(params.wikiSite ?? params.ARG_WIKISITE ?? 'en',
        this.getUIContext().getHostContext() as common.UIAbilityContext)
    })
    .onBackPressed(() => {
      if (this.vm.showingTemplate) { this.vm.back(); return true }
      return false
    })
  }
}

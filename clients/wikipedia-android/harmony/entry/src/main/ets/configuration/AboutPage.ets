import { common } from '@kit.AbilityKit'
import { RoutePayload } from '../launch/RoutePayload'
import { wikiTheme } from './WikiTheme'
import { tintFilter } from './IconTint'
import { WikiTopAppBar } from './components/WikiTopAppBar/WikiTopAppBar'
import { HtmlText } from './components/HtmlText/HtmlText'
import { AboutPageViewModel, AboutCredit } from './viewmodel/AboutPageViewModel'

@Builder
export function AboutPageBuilder() {
  AboutPage()
}

@ComponentV2
export struct AboutPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local vm: AboutPageViewModel = new AboutPageViewModel()

  private resolve(value: ResourceStr): string {
    return typeof value === 'string' ? value : this.getUIContext().getHostContext()?.resourceManager.getStringSync(value) ?? ''
  }

  private openExternal(url: string): void {
    (this.getUIContext().getHostContext() as common.UIAbilityContext)?.openLink(url).catch(() => {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.error_browser_not_found') })
    })
  }

  private openCreditUrl(url: string): void {
    (this.getUIContext().getHostContext() as common.UIAbilityContext)?.openLink(url)
  }

  private openLicense(asset: string): void {
    this.pathStack.pushPathByName('LicensePage', { asset: asset } as RoutePayload)
  }

  private logoClicked(): void {
    const message = this.vm.clickLogo()
    if (message) this.getUIContext().getPromptAction().showToast({ message: message })
  }

  @Builder
  private textSection(heading: ResourceStr, html: ResourceStr) {
    Column({ space: 8 }) {
      Text(heading).fontSize(16).fontColor(wikiTheme.primary)
      HtmlText({ text: this.resolve(html), copyOption: CopyOptions.LocalDevice,
        linkInteractionListener: (url: string) => this.openExternal(url) })
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder
  private creditLine(credit: AboutCredit) {
    Text() {
      Span(credit.title).fontColor(wikiTheme.progressive).onClick(() => this.openCreditUrl(credit.url))
      Span(' ').fontColor(wikiTheme.primary)
      Span(credit.comma ? $r('app.string.about_credit_license_comma') : $r('app.string.about_credit_license'))
        .fontColor(wikiTheme.progressive).onClick(() => this.openLicense(credit.asset))
      Span(' ').fontColor(wikiTheme.primary)
    }.fontSize(14).lineHeight(22.4).copyOption(CopyOptions.LocalDevice)
  }

  @Builder
  private creditSection() {
    Column({ space: 8 }) {
      Text($r('app.string.about_libraries_heading')).fontSize(16).fontColor(wikiTheme.primary)
      Flex({ wrap: FlexWrap.Wrap }) {
        // FOREACH-KEY: Library credit title and comma placement are loaded once from bundled license data.
        ForEach(this.vm.credits, (credit: AboutCredit) => {
          this.creditLine(credit)
        }, (credit: AboutCredit) => credit.asset)
      }.width('100%')
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        WikiTopAppBar({ title: $r('app.string.about_activity_title'), onNavigationClick: () => this.pathStack.pop() })
        Scroll() {
          Column() {
            Column({ space: 4 }) {
              Image($r('app.media.w_nav_mark')).width(88).height(88)
                .accessibilityText($r('app.string.about_logo_content_description'))
                .accessibilityDescription($r('app.string.about_logo_content_description'))
                .onClick(() => this.logoClicked())
              Image($r('app.media.wp_wordmark')).width(114).height(22).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.primary))
            }.alignItems(HorizontalAlign.Center).width('100%')
            Text(this.vm.versionName).fontColor(wikiTheme.primary)
              .padding({ top: 16, bottom: 16 }).copyOption(CopyOptions.LocalDevice)
            Column({ space: 32 }) {
              this.textSection($r('app.string.about_contributors_heading'), $r('app.string.about_contributors'))
              this.textSection($r('app.string.about_translators_heading'), $r('app.string.about_translators_translatewiki'))
              this.creditSection()
              this.textSection($r('app.string.about_app_license_heading'), $r('app.string.about_app_license'))
            }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 16, right: 16, top: 20 })
            Column({ space: 16 }) {
              Image($r('app.media.ic_wmf_logo')).width(24).height(24).supportSvg2(true)
                .colorFilter(tintFilter(wikiTheme.placeholder))
              HtmlText({ text: this.resolve($r('app.string.about_wmf')),
                style: { size: 12 }, color: wikiTheme.secondary,
                linkInteractionListener: (url: string) => this.openExternal(url) })
            }.alignItems(HorizontalAlign.Center).padding({ top: 24, bottom: 16 })
          }.alignItems(HorizontalAlign.Center).width('100%').padding({ top: 30 })
        }.align(Alignment.TopStart).layoutWeight(1).width('100%')
      }.alignItems(HorizontalAlign.Start).width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor(wikiTheme.paper)
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        this.vm.loadVersion(this.getUIContext().getHostContext() as common.UIAbilityContext)
      })
  }
}

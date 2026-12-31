import {
  ApplicationPasswordDialogViewModel,
  resolveSiteFromParam
} from './viewmodel/ApplicationPasswordDialogViewModel';
import { SiteCredentialRecord } from './service/SiteCredentialsStore';
import { ApplicationPasswordResultBus } from './service/ApplicationPasswordResultBus';
import { common } from '@kit.AbilityKit';

interface AutoAuthParams { extra_site?: Record<string, Object>; mockLoading?: boolean }

@Builder
export function ApplicationPasswordAutoAuthDialogPageBuilder() { ApplicationPasswordAutoAuthDialogPage() }

@ComponentV2
export struct ApplicationPasswordAutoAuthDialogPage {
  @Local private vm: ApplicationPasswordDialogViewModel = new ApplicationPasswordDialogViewModel();
  @Local private site?: SiteCredentialRecord;
  private pathStack: NavPathStack = new NavPathStack();

  private async openAuthorization(url: string): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      await ctx.openLink(url);
    } catch (_e) {
      this.vm.error = 'generic_error';
    }
  }
  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Center }) {
        Column().width('100%').height('100%').backgroundColor($r('app.color.background_color')).opacity(0.5)
          .onClick(() => { if (!this.vm.loading) this.pathStack.pop() })
        Column() {
          Image($r('app.media.ic_info_outlined')).width(32).height(32)
          Text($r('app.string.application_password_info_title')).fontSize(24).textAlign(TextAlign.Center).margin({ top: 16 })
          Scroll() {
            Column({ space: 16 }) {
              Text($r('app.string.application_password_info_description_1')).width('100%')
              if (this.vm.learnMoreExpanded) {
                Text($r('app.string.application_password_info_description_2')).width('100%')
                Text($r('app.string.application_password_info_description_3')).width('100%')
                Text($r('app.string.application_password_info_description_4')).width('100%')
              } else {
                Text($r('app.string.learn_more')).decoration({ type: TextDecorationType.Underline })
                  .fontColor($r('app.color.colorPrimary')).onClick(() => { this.vm.expandLearnMore(); })
              }
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').constraintSize({ maxHeight: 320 }).margin({ top: 16 }).align(Alignment.TopStart)
          Row({ space: 8 }) {
            Blank().layoutWeight(1)
            Button($r('app.string.cancel'), { type: ButtonType.Normal }).onClick(() => this.pathStack.pop())
            Button({ type: ButtonType.Normal }) {
              if (this.vm.loading) { LoadingProgress().width(16).height(16) }
              else { Text($r('app.string.create')) }
            }.enabled(!this.vm.loading).onClick(async () => {
              if (this.site === undefined) { this.pathStack.pop(); return; }
              const outcome = await this.vm.createFromSite(this.site);
              if (outcome === 'ok') { this.pathStack.pop(); return; }
              const redirect = ApplicationPasswordResultBus.consumeAuthorizationUrl();
              if (redirect.length > 0 && outcome === 'manual') {
                await this.openAuthorization(redirect);
                this.pathStack.pop();
                return;
              }
              if (outcome === 'error') { this.pathStack.pop(); }
            })
          }.width('100%').margin({ top: 24 })
        }.width('90%').padding(24).borderRadius(28)
          .backgroundColor($r('app.color.background_color'))
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const params = context.pathInfo.param as AutoAuthParams | undefined;
      void resolveSiteFromParam(params?.extra_site).then((site) => {
        this.site = site;
        if (this.site === undefined) { this.pathStack.pop(); }
      });
      if (params?.mockLoading) { this.vm.loading = true; }
    }).onBackPressed(() => this.vm.loading)
  }
}

import { ApplicationPasswordDialog } from './components/ApplicationPasswordDialog/ApplicationPasswordDialog';
import {
  ApplicationPasswordDialogViewModel,
  resolveSiteFromParam
} from './viewmodel/ApplicationPasswordDialogViewModel';
import { SiteCredentialRecord } from './service/SiteCredentialsStore';
import { ApplicationPasswordResultBus } from './service/ApplicationPasswordResultBus';
import { common } from '@kit.AbilityKit';

interface RequiredParams { extra_site?: Record<string, Object>; feature_name_arg?: string; mockLoading?: boolean }

@Builder
export function ApplicationPasswordRequiredDialogPageBuilder() { ApplicationPasswordRequiredDialogPage() }

@ComponentV2
export struct ApplicationPasswordRequiredDialogPage {
  @Local private featureName: string = '';
  @Local private hasFeatureName: boolean = false;
  @Local private vm: ApplicationPasswordDialogViewModel = new ApplicationPasswordDialogViewModel();
  private site?: SiteCredentialRecord;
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
        ApplicationPasswordDialog({
          title: $r('app.string.application_password_required'),
          description: this.hasFeatureName
            ? $r('app.string.application_password_required_description', this.featureName)
            : $r('app.string.application_password_info_description_1'),
          confirmText: $r('app.string.create'),
          isLoading: this.vm.loading,
          onDismiss: () => { if (!this.vm.loading) this.pathStack.pop() },
          onConfirm: async () => {
            if (this.site === undefined) { this.pathStack.pop(); return; }
            const outcome = await this.vm.createFromSite(this.site);
            if (outcome === 'ok') { this.pathStack.pop(); return; }
            if (outcome === 'manual') {
              const url = ApplicationPasswordResultBus.consumeAuthorizationUrl();
              if (url.length > 0) { await this.openAuthorization(url); }
              this.pathStack.pop();
              return;
            }
            this.pathStack.pop();
          }
        }).margin({ left: 24, right: 24 })
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const params = context.pathInfo.param as RequiredParams | undefined;
      void resolveSiteFromParam(params?.extra_site).then((site) => {
        this.site = site;
        if (this.site === undefined) { this.pathStack.pop(); }
      });
      this.hasFeatureName = params?.feature_name_arg !== undefined;
      this.featureName = params?.feature_name_arg ?? '';
      if (params?.mockLoading) { this.vm.loading = true; }
    }).onBackPressed(() => this.vm.loading)
  }
}

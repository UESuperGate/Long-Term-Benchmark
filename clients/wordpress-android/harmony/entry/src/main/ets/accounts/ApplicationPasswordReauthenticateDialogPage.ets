import { ApplicationPasswordDialog } from './components/ApplicationPasswordDialog/ApplicationPasswordDialog';
import { ApplicationPasswordDialogViewModel } from './viewmodel/ApplicationPasswordDialogViewModel';
import { ApplicationPasswordResultBus } from './service/ApplicationPasswordResultBus';
import { common } from '@kit.AbilityKit';

@Builder
export function ApplicationPasswordReauthenticateDialogPageBuilder() { ApplicationPasswordReauthenticateDialogPage() }

@ComponentV2
export struct ApplicationPasswordReauthenticateDialogPage {
  // OVERLAY: ApplicationPasswordDialog
  @Local private showApplicationPasswordDialog: boolean = true;
  @Local private vm: ApplicationPasswordDialogViewModel = new ApplicationPasswordDialogViewModel();
  private siteUrl: string = '';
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
          .onClick(() => this.pathStack.pop())
        if (this.showApplicationPasswordDialog) {
          ApplicationPasswordDialog({
            title: $r('app.string.application_password_invalid'),
            description: $r('app.string.application_password_invalid_description'),
            confirmText: $r('app.string.log_in'),
            isLoading: this.vm.loading,
            onDismiss: () => this.pathStack.pop(),
            onConfirm: async () => {
              const outcome = await this.vm.loginForSiteUrl(this.siteUrl);
              if (outcome === 'ok') {
                const url = ApplicationPasswordResultBus.consumeAuthorizationUrl();
                if (url.length > 0) { await this.openAuthorization(url); }
                this.pathStack.pop();
              } else {
                this.pathStack.pop();
              }
            }
          }).margin({ left: 24, right: 24 })
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const params = context.pathInfo.param as ReauthParams | undefined;
      this.siteUrl = params?.site_url_arg ?? '';
      if (params?.mockLoading) { this.vm.loading = true; }
    })
  }
}

interface ReauthParams { site_url_arg?: string; mockLoading?: boolean }

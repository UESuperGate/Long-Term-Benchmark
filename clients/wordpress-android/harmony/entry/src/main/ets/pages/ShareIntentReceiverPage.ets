import { ShareIntentEditorRouteParams } from '../navigation/CommonRouteParams';
import { common, Want } from '@kit.AbilityKit';
import { ShareIntentReceiverPage2 } from './ShareIntentReceiverPage2';
import { switchMainTab } from './MainShell';
import { ShareIntentReceiverPageViewModel } from './viewmodel/ShareIntentReceiverPageViewModel';
import { ShareIntentSession } from '../sharing/ShareIntentSession';
import { WordPressBootstrap } from '../persistence/WordPressBootstrap';

@Builder
export function ShareIntentReceiverPageBuilder() {
  ShareIntentReceiverPage()
}

@ComponentV2
export struct ShareIntentReceiverPage {
  @Local vm: ShareIntentReceiverPageViewModel = new ShareIntentReceiverPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();
  private abilityContext?: common.UIAbilityContext;
  private shareListener: (want: Want) => void = async (want: Want) => {
    ShareIntentSession.setWant(want);
    if (this.abilityContext !== undefined) {
      await this.vm.loadFromSession(this.abilityContext);
      this.afterLoad();
    }
  };

  aboutToAppear(): void {
    ShareIntentSession.subscribe(this.shareListener);
  }

  aboutToDisappear(): void {
    ShareIntentSession.unsubscribe(this.shareListener);
  }

  private uiContext(): common.UIAbilityContext {
    return getContext(this) as common.UIAbilityContext;
  }

  private finishPage(): void {
    if (this.pathStack.size() > 0) {
      this.pathStack.pop();
    }
  }

  private async openTarget(siteId: number, mediaLibrary: boolean): Promise<void> {
    const exists = await this.vm.resolveSiteForShare(siteId);
    if (!exists) {
      this.vm.showNoSiteToastAndClose(() => this.finishPage());
      return;
    }
    await this.vm.persistLastUsedSite(siteId);
    const input = this.vm.input;
    switchMainTab('MySitePage');
    this.pathStack.clear();
    const shareParams: ShareIntentEditorRouteParams = {
      siteId: siteId,
      action: input.action ?? '',
      mimeType: input.mimeType ?? '',
      text: input.text ?? '',
      subject: input.subject ?? '',
      mediaUris: input.mediaUris ?? [],
      browserType: 'BROWSER'
    };
    this.pathStack.pushPathByName(mediaLibrary ? 'MediaBrowserPage' : 'GutenbergKitPage', shareParams);
  }

  private afterLoad(): void {
    if (this.vm.state === 'noSite') {
      this.vm.showNoSiteToastAndClose(() => this.finishPage());
    } else if (this.vm.state === 'login') {
      this.pathStack.pushPathByName('LoginShell', 'LoginPrologueRevampedPage', async () => {
        await this.vm.reloadAfterLogin(this.uiContext());
        if (this.vm.state === 'noSite') {
          this.vm.showNoSiteToastAndClose(() => this.finishPage());
        } else if (this.vm.state === 'direct' && this.vm.input.siteIds && this.vm.input.siteIds.length === 1) {
          this.openTarget(this.vm.input.siteIds[0], false);
        }
      });
    } else if (this.vm.state === 'direct' && this.vm.input.siteIds && this.vm.input.siteIds.length === 1) {
      this.openTarget(this.vm.input.siteIds[0], false);
    }
  }

  private async start(): Promise<void> {
    this.abilityContext = this.uiContext();
    await WordPressBootstrap.initialize(this.abilityContext);
    await this.vm.loadFromSession(this.abilityContext);
    this.afterLoad();
  }

  build() {
    NavDestination() {
      Column() {
        if (this.vm.state === 'chooser') {
          ShareIntentReceiverPage2({
            sites: this.vm.input.sites ?? [],
            sharingMedia: this.vm.input.mimeType !== 'text/plain',
            lastUsedSiteId: this.vm.lastUsedSiteId,
            onShare: (action: string, siteId: number) => {
              if (siteId >= 0) {
                this.openTarget(siteId, action === 'media_library');
              }
            }
          })
        }
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.start();
    })
  }
}
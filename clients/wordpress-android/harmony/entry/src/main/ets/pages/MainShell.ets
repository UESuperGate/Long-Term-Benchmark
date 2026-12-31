import { MePage2 } from './MePage2';
import { NotificationsListHost } from '../notifications/NotificationsListHost';
import { notificationListNavigation } from '../notifications/model/NotificationListNavigation';
import { ReaderPage } from '../reader/ReaderPage';
import { MySitePage } from '../sites/MySitePage';
import { MainBottomSheet } from './components/MainBottomSheet/MainBottomSheet';
import { MainActionType } from './model/MainBottomSheet/MainBottomSheetModels';
import { common } from '@kit.AbilityKit';
import { WPMainShellViewModel } from './viewmodel/WPMainShellViewModel';
import { IntegrationOverlayHost } from './IntegrationOverlayHost';
import { NotificationsDetailRouteParams, UrlRouteParams } from '../navigation/CommonRouteParams';
import { MainBottomSheetParams } from './model/MainBottomSheet/MainBottomSheetModels';
import { SiteCapabilityFlags } from './viewmodel/WPMainShellViewModel';

let mainTabSwitch: ((name: string) => void) | undefined;
export function switchMainTab(name: string): void { mainTabSwitch?.(name); }

@ComponentV2
export struct MainShell {
  @Local shellVm: WPMainShellViewModel = new WPMainShellViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    mainTabSwitch = (next: string) => this.switchTo(next);
    this.pathStack = this.queryNavigationInfo()?.pathStack ?? this.pathStack;
    notificationListNavigation.openDetail = (noteId: string, filter: string) => {
      const detailParams: NotificationsDetailRouteParams = { noteId, filter };
      this.pathStack.pushPathByName('NotificationsDetailPage', detailParams);
    };
    notificationListNavigation.requestPermission = () => {
      // Wave-2: runtime notification permission prompt (NotificationsListPageViewModel parity).
    };
    notificationListNavigation.openTerms = () => {
      const tosParams: UrlRouteParams = { url: 'https://wordpress.com/tos/' };
      this.pathStack.pushPathByName('SupportWebViewPage', tosParams);
    };
    notificationListNavigation.openFaq = () => {
      const faqParams: UrlRouteParams = { url: 'https://apps.wordpress.com/support/mobile' };
      this.pathStack.pushPathByName('SupportWebViewPage', faqParams);
    };
    this.shellVm.initialize(getContext(this) as common.Context);
  }

  aboutToDisappear(): void {
    mainTabSwitch = undefined;
  }

  private switchTo(next: string): void {
    if (next === 'MySitePage') {
      this.shellVm.activeTab = 'MySitePage';
    } else if (["MePage2", "NotificationsListPage", "ReaderPage"].includes(next)) {
      this.shellVm.activeTab = next;
    } else {
      this.pathStack.pushPathByName(next, this.shellVm.createRouteParams());
    }
  }

  private async onCreateAction(actionType: MainActionType): Promise<void> {
    const route = await this.shellVm.onCreateAction(actionType);
    if (route !== undefined) {
      this.pathStack.pushPathByName(route, this.shellVm.createRouteParams());
    }
  }

  private siteFlags(): SiteCapabilityFlags {
    return this.shellVm.siteCapabilityFlags();
  }

  private bottomSheetParams(): MainBottomSheetParams {
    const flags = this.shellVm.siteCapabilityFlags();
    const params: MainBottomSheetParams = {
      showBloggingPrompt: false,
      canCreatePage: flags.canEditPages,
      showVoiceAction: false
    };
    return params;
  }

  @Builder
  private createSheet() {
    MainBottomSheet({
      sheetParams: this.bottomSheetParams(),
      onDismiss: () => { this.shellVm.showCreateSheet = false; },
      onCreateAction: (actionType: MainActionType) => { this.onCreateAction(actionType); },
      onAnswerPrompt: () => {},
      onHelpPrompt: () => { this.pathStack.pushPathByName('BloggingPromptsListPage', null); }
    })
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        IntegrationOverlayHost()
        Column() {
          if (this.shellVm.activeTab === 'MePage2') {
            MePage2({ onNavigate: (next: string) => this.switchTo(next) })
          } else if (this.shellVm.activeTab === 'NotificationsListPage') {
            NotificationsListHost({
              onNavigate: (next: string) => this.switchTo(next),
              selectedSiteExists: this.siteFlags().hasSite,
              restConnectionAvailable: this.siteFlags().accessedViaWpComRest,
              permissionWarning: false
            })
          } else if (this.shellVm.activeTab === 'ReaderPage') {
            ReaderPage({ onNavigate: (next: string) => this.switchTo(next) })
          } else {
            MySitePage({
              onNavigate: (next: string) => this.switchTo(next),
              onRefresh: () => { this.shellVm.refreshSiteOrAccount(); },
              onRemindJetpackLater: () => { this.shellVm.remindJetpackLater(); },
              onHideJetpackCard: () => { this.shellVm.hideJetpackCard(); },
              hasSite: this.siteFlags().hasSite,
              siteTitle: this.shellVm.selectedSite?.name ?? '',
              siteUrl: this.shellVm.selectedSite?.url ?? '',
              accountName: this.shellVm.accountName,
              accountAvatar: this.shellVm.accountAvatar,
              canEditPages: this.siteFlags().canEditPages,
              isSelfHostedAdmin: this.siteFlags().isSelfHostedAdmin,
              experimentalPostTypes: this.siteFlags().experimentalPostTypes,
              canManageOptions: this.siteFlags().canManageOptions,
              accessedViaWpComRest: this.siteFlags().accessedViaWpComRest,
              canEditThemeOptions: this.siteFlags().canEditThemeOptions,
              hasApplicationPassword: this.siteFlags().hasApplicationPassword,
              selfHostedRest: this.siteFlags().selfHostedRest,
              showWpAdmin: this.siteFlags().showWpAdmin,
              showJetpackFeature: this.siteFlags().showJetpackFeature
            })
          }
        }
        .layoutWeight(1)
        .width('100%')
      }
      .width('100%')
      .height('100%')

      if (this.shellVm.canShowCreateFab()) {
        Button() {
          Image($r('app.media.ic_posts_white_24dp')).width(24).height(24)
        }
        .width(56).height(56).borderRadius(28)
        .margin({ right: 16, bottom: 16 })
        .onClick(() => {
          if (this.shellVm.hasFullSiteAccess()) {
            this.shellVm.showCreateSheet = true;
          } else {
            this.onCreateAction(MainActionType.CREATE_NEW_POST);
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet(this.shellVm.showCreateSheet, this.createSheet(), {
      height: SheetSize.FIT_CONTENT,
      showClose: true,
      onDisappear: () => { this.shellVm.showCreateSheet = false; }
    })
  }
}
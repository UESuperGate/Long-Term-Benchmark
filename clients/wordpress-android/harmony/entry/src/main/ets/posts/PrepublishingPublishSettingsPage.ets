import { PrepublishingToolbar } from './components/PrepublishingAddCategoryPage/PrepublishingToolbar';
import { PublishSettingsOverlays } from './components/PrepublishingPublishSettingsPage/PublishSettingsOverlays';
import { PublishSettingsRow } from './components/PrepublishingPublishSettingsPage/PublishSettingsRow';
import { PrepublishingPublishSettingsParams } from './model/PrepublishingPublishSettingsPage/PrepublishingPublishSettingsModels';
import { PrepublishingPublishSettingsPageViewModel } from './viewmodel/PrepublishingPublishSettingsPageViewModel';

@Builder
export function PrepublishingPublishSettingsPageBuilder() {
  PrepublishingPublishSettingsPage()
}

// PrepublishingPublishSettingsFragment.kt, prepublishing_published_settings_fragment.xml, PublishSettingsFragment.kt
@ComponentV2
export struct PrepublishingPublishSettingsPage {
  @Local private vm: PrepublishingPublishSettingsPageViewModel = new PrepublishingPublishSettingsPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private publishDateSubtitle(): ResourceStr {
    if (this.vm.uiModel.publishDateLabel.length > 0) {
      return this.vm.uiModel.publishDateLabel;
    }
    return $r('app.string.immediately');
  }

  private observeViewModel(): void {
    this.vm.onNavigateHome = () => {
      this.pathStack.pop();
    };
    this.vm.onMessage = (message: Resource) => {
      this.getUIContext().getPromptAction().showToast({ message: message, duration: 2000 });
    };
    this.vm.onAddToCalendarIntent = (title: string, description: string, startTimeMs: number) => {
      // TODO(data-layer): HarmonyOS calendar via StartAbility / calendar extension
      console.info(`PrepublishingPublishSettings: add to calendar ${title} @ ${startTimeMs}`);
      this.getUIContext().getPromptAction().showToast({
        message: $r('app.string.post_settings_no_calendar_app_exists'),
        duration: 2000
      });
    };
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        PrepublishingToolbar({
          toolbarTitle: $r('app.string.prepublishing_nudges_toolbar_title_publish'),
          onBack: () => this.vm.onBackButtonClicked()
        })

        Column() {
          PublishSettingsRow({
            title: $r('app.string.post_settings_time_and_date'),
            subtitle: this.publishDateSubtitle(),
            showSubtitle: true,
            rowEnabled: true,
            onRowClick: () => this.vm.onDateAndTimeRowClick()
          })

          if (this.vm.uiModel.notificationVisible) {
            PublishSettingsRow({
              title: $r('app.string.post_settings_notification'),
              subtitle: this.vm.uiModel.notificationLabelRes,
              showSubtitle: true,
              rowEnabled: this.vm.uiModel.notificationEnabled,
              onRowClick: () => this.vm.onNotificationRowClick()
            })

            PublishSettingsRow({
              title: $r('app.string.post_settings_add_to_calendar'),
              subtitle: '',
              showSubtitle: false,
              rowEnabled: this.vm.uiModel.notificationEnabled,
              onRowClick: () => this.vm.onAddToCalendarClicked()
            })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)

      PublishSettingsOverlays({ vm: this.vm })
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bottom_bar_notification_badge'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.observeViewModel();
      this.vm.start(ctx.pathInfo.param as PrepublishingPublishSettingsParams | undefined);
    })
    .onBackPressed(() => {
      this.vm.onBackButtonClicked();
      return true;
    })
  }
}
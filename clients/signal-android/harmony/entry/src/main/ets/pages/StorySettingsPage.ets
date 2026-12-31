import { StorySettingsPageViewModel } from './viewmodel/StorySettingsPageViewModel'

@Builder
export function StorySettingsPageBuilder() { StorySettingsPage() }

@ComponentV2
export struct StorySettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: StorySettingsPageViewModel = new StorySettingsPageViewModel()

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          if (this.model.storiesEnabled) {
            Text($r('app.string.StoriesPrivacySettingsFragment__story_updates_automatically_disappear'))
              .margin({ top: 16, bottom: 20 })
            Text($r('app.string.StoriesPrivacySettingsFragment__stories'))
            Row() {
              Text('+').width(40).height(40).textAlign(TextAlign.Center)
              Text($r('app.string.NewStoryItem__new_story')).margin({ left: 16 })
            }.width('100%').height(64).onClick(() => {
              // UNWIRED: StoriesPrivacySettingsFragment.kt:122 — ChooseStoryTypeBottomSheet is not yet integrated.
            })
            Divider()
            Row() {
              Column() {
                Text($r('app.string.StoriesPrivacySettingsFragment__view_receipts'))
                Text($r('app.string.StoriesPrivacySettingsFragment__see_and_share'))
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Toggle({ type: ToggleType.Switch, isOn: this.model.viewReceipts })
                .onChange(() => { this.model.toggleReceipts() })
            }.width('100%')
            if (this.model.archiveAvailable) {
              Divider()
              Text($r('app.string.StoryArchive__archive'))
              Row() {
                Column() {
                  Text($r('app.string.StoryArchive__keep_stories_in_archive'))
                  Text($r('app.string.StoryArchive__save_stories_after_they_expire'))
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                Toggle({ type: ToggleType.Switch, isOn: this.model.archiveEnabled })
                  .onChange(() => { this.model.toggleArchive() })
              }.width('100%')
              if (this.model.archiveEnabled) {
                Text($r('app.string.StoryArchive__keep_stories_for')).onClick(() => {
                  // UNWIRED: StoriesPrivacySettingsFragment.kt:177 — archive duration dialog is not yet integrated.
                })
              }
            }
            Divider()
            Column() {
              Text($r('app.string.StoriesPrivacySettingsFragment__turn_off_stories'))
              Text($r('app.string.StoriesPrivacySettingsFragment__if_you_opt_out'))
            }.alignItems(HorizontalAlign.Start).onClick(() => {
              // UNWIRED: StoriesPrivacySettingsFragment.kt:201 — disable confirmation and repository are not yet integrated.
            })
          } else {
            Column() {
              Text($r('app.string.StoriesPrivacySettingsFragment__turn_on_stories'))
              Text($r('app.string.StoriesPrivacySettingsFragment__share_and_view'))
            }.alignItems(HorizontalAlign.Start).onClick(() => { this.model.storiesEnabled = true })
          }
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.align(Alignment.TopStart)
    }
    .title($r('app.string.StoriesPrivacySettingsFragment__story_privacy'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}

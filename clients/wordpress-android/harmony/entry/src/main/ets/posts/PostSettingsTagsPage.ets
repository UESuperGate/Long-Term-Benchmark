import { PostSettingsTagsPageViewModel } from './viewmodel/PostSettingsTagsPageViewModel';

interface TagsPageParams {
  KEY_TAGS?: string;
}

@Builder
export function PostSettingsTagsPageBuilder() {
  PostSettingsTagsPage()
}

@ComponentV2
export struct PostSettingsTagsPage {
  @Local private vm: PostSettingsTagsPageViewModel = new PostSettingsTagsPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  private finishSelection(): void {
    this.pathStack.pop({ keySelectedTags: this.vm.tags });
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button($r('app.string.back')).onClick(() => this.finishSelection())
          Text($r('app.string.post_settings_tags')).layoutWeight(1)
        }.width('100%')
        // The separately owned PostSettingsTagsPage2 must be embedded here by integration.
        TextArea({ placeholder: $r('app.string.tags_separate_with_commas'), text: this.vm.tags })
          .onChange((value: string) => { this.vm.tags = value; })
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('app.color.design_default_color_surface'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as TagsPageParams;
      if (params && params.KEY_TAGS) {
        this.vm.tags = params.KEY_TAGS;
      }
    })
    .onBackPressed(() => { this.finishSelection(); return true; })
  }
}

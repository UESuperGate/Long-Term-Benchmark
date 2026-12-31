import { GutenbergContainerPageViewModel } from './viewmodel/GutenbergContainerPageViewModel';

/** Native fallback while the Gutenberg React Native editor bridge is unavailable. */
@ComponentV2
export struct GutenbergContainerContent {
  @Param title: string = '';
  @Param content: string = '';
  @Event onTitleChange: (value: string) => void = () => {};
  @Event onContentChange: (value: string) => void = () => {};

  build() {
    Column() {
      TextInput({ text: this.title, placeholder: $r('app.string.post_title') })
        .onChange((value: string) => this.onTitleChange(value));
      TextArea({ text: this.content, placeholder: $r('app.string.editor_content_hint') })
        .layoutWeight(1)
        .width('100%')
        .onChange((value: string) => this.onContentChange(value));
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Start);
  }
}

@Builder
export function GutenbergContainerPageBuilder() {
  GutenbergContainerPage();
}

@ComponentV2
export struct GutenbergContainerPage {
  @Local private vm: GutenbergContainerPageViewModel = new GutenbergContainerPageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      GutenbergContainerContent({
        title: this.vm.title,
        content: this.vm.content,
        onTitleChange: (value: string) => this.vm.setTitle(value),
        onContentChange: (value: string) => this.vm.setContent(value)
      });
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.background_color'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack; });
  }
}

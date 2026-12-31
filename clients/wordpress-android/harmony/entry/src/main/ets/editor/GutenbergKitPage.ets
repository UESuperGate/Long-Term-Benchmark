import { GutenbergKitPageViewModel } from './viewmodel/GutenbergKitPageViewModel';

@Builder
export function GutenbergKitPageBuilder() {
  GutenbergKitPage()
}

@ComponentV2
export struct GutenbergKitPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: GutenbergKitPageViewModel = new GutenbergKitPageViewModel();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button($r('app.string.cpt_back')).onClick(() => {
            void this.vm.trySaveOnExit().then(() => this.pathStack.pop());
          })
        }.width('100%')
        TextInput({ placeholder: $r('app.string.post_title'), text: this.vm.title })
          .onChange((value: string) => this.vm.setTitle(value))
        TextArea({ placeholder: $r('app.string.editor_content_hint'), text: this.vm.content })
          .layoutWeight(1)
          .onChange((value: string) => this.vm.setContent(value))
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as Record<string, Object>;
      this.vm.configure({
        siteLocalId: typeof params?.siteLocalId === 'number' ? params.siteLocalId as number : undefined,
        postLocalId: typeof params?.postLocalId === 'number' ? params.postLocalId as number : undefined,
        title: typeof params?.title === 'string' ? params.title as string : undefined,
        content: typeof params?.content === 'string' ? params.content as string : undefined,
        isNewPost: params?.isNewPost !== false
      });
    })
  }
}

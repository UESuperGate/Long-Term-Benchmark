import { EditPostPageViewModel } from './viewmodel/EditPostPageViewModel';

@Builder
export function EditPostPageBuilder() {
  EditPostPage()
}

@ComponentV2
export struct EditPostPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: EditPostPageViewModel = new EditPostPageViewModel();

  build() {
    NavDestination() {
      Column() {
        // new_edit_post_activity.xml and edit_post_header.xml
        Row() {
          Image($r('app.media.chevron_left')).width(24).height(24)
            .onClick(() => {
              void this.vm.trySaveOnExit().then(() => this.pathStack.pop());
            });
          Image($r('app.media.bg_rectangle_placeholder_radius_2dp_globe_32dp')).width(32).height(32);
          Blank();
          Image($r('app.media.undo')).width(24).height(24).opacity(0.4);
          Image($r('app.media.redo')).width(24).height(24).opacity(0.4);
          // OVERLAY: PrepublishingBottomSheet requires the post data layer.
          Text($r('app.string.post_status_publish_post')).opacity(0.4);
        }.width('100%').padding({ left: 16, right: 16 });

        Scroll() {
          Column() {
            // fragment_aztec_editor.xml, title and content fields.
            TextInput({ placeholder: $r('app.string.post_title'), text: this.vm.title })
              .fontSize(24).fontWeight(FontWeight.Bold).padding(16)
              .onChange((value: string) => this.vm.setTitle(value));
            TextArea({ placeholder: $r('app.string.editor_content_hint'), text: this.vm.content })
              .padding(16).layoutWeight(1)
              .onChange((value: string) => this.vm.setContent(value));
          }.width('100%').alignItems(HorizontalAlign.Start);
        }.layoutWeight(1).width('100%').align(Alignment.TopStart);
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start);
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
    });
  }
}

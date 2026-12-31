import { NicknamePageViewModel } from './viewmodel/NicknamePageViewModel';

interface NicknamePageParams {
  isEditing?: boolean;
}

@Builder
export function NicknamePageBuilder() {
  NicknamePage();
}

@ComponentV2
export struct NicknamePage {
  @Local private model: NicknamePageViewModel = new NicknamePageViewModel();
  private pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop());
          Text($r('app.string.NicknameActivity__nickname')).layoutWeight(1);
        }.width('100%');
        Scroll() {
          Column() {
            Text($r('app.string.NicknameActivity__nicknames_amp_notes'))
              .fontColor($r('app.color.signal_colorOnSurfaceVariant')).width('100%');
            // TODO(data-layer): render the recipient avatar.
            Blank().width(80).height(80).margin({ top: 24, bottom: 24 });
            TextInput({ placeholder: $r('app.string.NicknameActivity__first_name'), text: this.model.firstName })
              .margin({ bottom: 20 }).onChange((value: string) => { this.model.firstName = value; });
            TextInput({ placeholder: $r('app.string.NicknameActivity__last_name'), text: this.model.lastName })
              .margin({ bottom: 20 }).onChange((value: string) => { this.model.lastName = value; });
            TextArea({ placeholder: $r('app.string.NicknameActivity__note'), text: this.model.note })
              .margin({ bottom: 20 }).onChange((value: string) => { this.model.note = value; });
          }.width('100%').alignItems(HorizontalAlign.Start);
        }.layoutWeight(1).align(Alignment.TopStart);
        Row() {
          if (this.model.isEditing) {
            // TODO(data-layer): confirm and delete the stored nickname and note.
            Button($r('app.string.delete'));
          }
          Blank();
          // TODO(data-layer): persist and pop only when save succeeds.
          Button($r('app.string.NicknameActivity__save')).enabled(this.model.canSave());
        }.width('100%').margin({ bottom: 20 });
      }.width('100%').height('100%').padding({ left: 16, right: 16 });
    }.hideTitleBar(true).backgroundColor($r('app.color.signal_colorSurface'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        const params = ctx.pathInfo.param as NicknamePageParams | undefined;
        this.model.setEditing(params?.isEditing ?? false);
      });
  }
}

import { AvatarColorPair } from '../../model/VectorAvatarCreationPage/AvatarTypes';
import { backgroundColorResourceForCode } from '../../model/VectorAvatarCreationPage/AvatarsCatalog';

@ComponentV2
export struct AvatarColorPickerItem {
  @Param color: AvatarColorPair = { code: 'A210', backgroundColor: 0xFFD7D7D9, foregroundColor: 0xFF5C5C5C };
  @Param selected: boolean = false;
  @Param onSelect: (color: AvatarColorPair) => void = () => {};

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .borderRadius('50%')
        .backgroundColor(backgroundColorResourceForCode(this.color.code))
        .padding(4);
      if (this.selected) {
        Column()
          .width('100%')
          .height('100%')
          .border({
            width: 3,
            color: $r('app.color.signal_background_primary'),
            radius: '50%',
          })
          .hitTestBehavior(HitTestMode.None);
      }
    }
    .width('100%')
    .aspectRatio(1)
    .onClick(() => {
      this.onSelect(this.color);
    });
  }
}
import { AvatarPickerAvatarImage } from './AvatarPickerAvatarImage';
import { PickerAvatar, avatarCanDelete } from '../../model/AvatarPickerPage/AvatarPickerTypes';

@ComponentV2
export struct AvatarPickerSelectableItem {
  @Param avatar: PickerAvatar = {
    kind: 'vector',
    key: 'avatar_abstract_01',
    colorCode: 'A130',
    databaseId: 'not_set',
  };
  @Param selected: boolean = false;
  @Param onSelect: (avatar: PickerAvatar) => void = () => {};
  @Param onEdit: (avatar: PickerAvatar) => void = () => {};
  @Param onDelete: (avatar: PickerAvatar) => void = () => {};

  @Local private menuVisible: boolean = false;
  @Local private innerSize: number = 72;

  aboutToAppear(): void {
    this.innerSize = this.selected ? 56 : 72;
  }

  aboutToUpdate(): void {
    this.innerSize = this.selected ? 56 : 72;
  }

  @Builder
  deleteMenu() {
    Menu() {
      MenuItem({
        content: $r('app.string.delete'),
      })
        .onClick(() => {
          this.menuVisible = false;
          this.onDelete(this.avatar);
        });
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Stack({ alignContent: Alignment.Center }) {
        AvatarPickerAvatarImage({
          avatar: this.avatar,
          contentDescription: '',
          diameter: this.innerSize,
        });
        if (this.selected) {
          Column()
            .width(this.innerSize)
            .height(this.innerSize)
            .borderRadius(9999)
            .backgroundColor($r('app.color.signal_colorOnSurface'))
            .opacity(0.2)
            .hitTestBehavior(HitTestMode.None);
          Image($r('app.media.symbol_edit_24'))
            .width(24)
            .height(24)
            .fillColor($r('app.color.signal_colorOnCustom'))
            .hitTestBehavior(HitTestMode.None);
        }
      }
      .width(72)
      .height(72)
      .border({
        width: this.selected ? 3 : 0,
        color: $r('app.color.signal_colorOnSurface'),
      })
      .borderRadius(9999)
      .clip(true)
      .onClick(() => {
        if (!this.selected) {
          this.onSelect(this.avatar);
        } else {
          this.onEdit(this.avatar);
        }
      })
      .gesture(
        LongPressGesture().onAction(() => {
          if (avatarCanDelete(this.avatar)) {
            this.menuVisible = true;
          }
        }),
      )
      .bindContextMenu(this.menuVisible, this.deleteMenu, {
        onDisappear: () => {
          this.menuVisible = false;
        },
      });
    }
    .width(72)
    .height(72);
  }
}
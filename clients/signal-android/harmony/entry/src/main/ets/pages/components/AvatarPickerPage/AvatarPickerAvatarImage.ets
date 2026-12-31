import { PickerAvatar, VectorPickerAvatar } from '../../model/AvatarPickerPage/AvatarPickerTypes';

function vectorMedia(avatar: VectorPickerAvatar): Resource {
  switch (avatar.key) {
    case 'avatar_abstract_01': return $r('app.media.ic_avatar_abstract_01');
    case 'avatar_abstract_02': return $r('app.media.ic_avatar_abstract_02');
    case 'avatar_abstract_03': return $r('app.media.ic_avatar_abstract_03');
    case 'avatar_cat': return $r('app.media.ic_avatar_cat');
    case 'avatar_dog': return $r('app.media.ic_avatar_dog');
    case 'avatar_fox': return $r('app.media.ic_avatar_fox');
    case 'avatar_tucan': return $r('app.media.ic_avatar_tucan');
    case 'avatar_sloth': return $r('app.media.ic_avatar_sloth');
    case 'avatar_dinosaur': return $r('app.media.ic_avatar_dinosour');
    case 'avatar_pig': return $r('app.media.ic_avatar_pig');
    case 'avatar_incognito': return $r('app.media.ic_avatar_incognito');
    case 'avatar_heart': return $r('app.media.ic_avatar_heart');
    case 'avatar_house': return $r('app.media.ic_avatar_house');
    case 'avatar_melon': return $r('app.media.ic_avatar_melon');
    case 'avatar_drink': return $r('app.media.ic_avatar_drink');
    case 'avatar_celebration': return $r('app.media.ic_avatar_celebration');
    case 'avatar_balloon': return $r('app.media.ic_avatar_balloon');
    case 'avatar_book': return $r('app.media.ic_avatar_book');
    case 'avatar_briefcase': return $r('app.media.ic_avatar_briefcase');
    case 'avatar_sunset': return $r('app.media.ic_avatar_sunset');
    case 'avatar_surfboard': return $r('app.media.ic_avatar_surfboard');
    case 'avatar_soccerball': return $r('app.media.ic_avatar_soccerball');
    case 'avatar_football': return $r('app.media.ic_avatar_football');
    default: return $r('app.media.ic_avatar_ghost');
  }
}

@ComponentV2
export struct AvatarPickerAvatarImage {
  @Param avatar: PickerAvatar | null = null;
  @Param contentDescription: ResourceStr = '';
  @Param diameter: number = 72;

  private accessibilityLabel(): string {
    return typeof this.contentDescription === 'string' ? this.contentDescription : '';
  }

  build() {
    if (this.avatar === null) {
      Circle()
        .width(this.diameter)
        .height(this.diameter)
        .fill($r('app.color.signal_colorSurfaceVariant'))
        .accessibilityDescription(this.accessibilityLabel())
    } else if (this.avatar.kind === 'vector') {
      Image(vectorMedia(this.avatar))
        .width(this.diameter)
        .height(this.diameter)
        .objectFit(ImageFit.Cover)
        .borderRadius(this.diameter / 2)
        .accessibilityText(this.accessibilityLabel())
        .accessibilityDescription(this.accessibilityLabel())
    } else if (this.avatar.kind === 'text') {
      Stack({ alignContent: Alignment.Center }) {
        Circle()
          .width(this.diameter)
          .height(this.diameter)
          .fill($r('app.color.signal_colorPrimary'))
        Text(this.avatar.text.length > 0 ? this.avatar.text.substring(0, 1).toUpperCase() : '?')
          .fontSize(24)
          .fontColor($r('app.color.signal_colorOnPrimary'))
      }
      .width(this.diameter)
      .height(this.diameter)
      .accessibilityText(this.accessibilityLabel())
      .accessibilityDescription(this.accessibilityLabel())
    } else {
      Stack({ alignContent: Alignment.Center }) {
        Circle()
          .width(this.diameter)
          .height(this.diameter)
          .fill($r('app.color.signal_colorSurfaceVariant'))
      }
      .width(this.diameter)
      .height(this.diameter)
      .accessibilityText(this.accessibilityLabel())
      .accessibilityDescription(this.accessibilityLabel())
    }
  }
}
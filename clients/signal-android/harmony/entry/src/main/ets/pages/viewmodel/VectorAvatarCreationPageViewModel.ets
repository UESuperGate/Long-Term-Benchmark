import {
  AvatarColorItemModel,
  AvatarColorPair,
  VectorAvatarBundle,
  VectorAvatarCreationPageParams,
  VectorAvatarModel,
} from '../model/VectorAvatarCreationPage/AvatarTypes';
import {
  AVATAR_COLOR_LIST,
  bundleFromVectorAvatar,
  defaultMockVectorAvatar,
  vectorAvatarFromBundle,
} from '../model/VectorAvatarCreationPage/AvatarsCatalog';

@ObservedV2
export class VectorAvatarCreationPageViewModel {
  @Trace currentAvatar: VectorAvatarModel = defaultMockVectorAvatar();

  initFromParams(params: VectorAvatarCreationPageParams | undefined | null): void {
  // TODO(data-layer): require vector_avatar args when launched from AvatarPickerPage.
    if (params?.vectorAvatar !== undefined) {
      this.currentAvatar = vectorAvatarFromBundle(params.vectorAvatar);
    } else {
      this.currentAvatar = defaultMockVectorAvatar();
    }
  }

  colorItems(): AvatarColorItemModel[] {
    const selectedCode = this.currentAvatar.color.code;
    return AVATAR_COLOR_LIST.map((color: AvatarColorPair): AvatarColorItemModel => ({
      color,
      selected: color.code === selectedCode,
    }));
  }

  setColor(colorPair: AvatarColorPair): void {
    this.currentAvatar = {
      key: this.currentAvatar.key,
      color: colorPair,
      databaseId: this.currentAvatar.databaseId,
    };
  }

  resultBundle(): VectorAvatarBundle {
    return bundleFromVectorAvatar(this.currentAvatar);
  }
}
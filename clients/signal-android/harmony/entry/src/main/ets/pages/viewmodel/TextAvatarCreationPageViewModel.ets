import { AvatarColorItemModel, AvatarColorPair } from '../model/VectorAvatarCreationPage/AvatarTypes';
import { AVATAR_COLOR_LIST } from '../model/VectorAvatarCreationPage/AvatarsCatalog';
import {
  bundleFromTextAvatar,
  defaultMockTextAvatar,
  textAvatarFromBundle,
  trimToAvatarTextLength,
} from '../model/TextAvatarCreationPage/TextAvatarCatalog';
import { TextAvatarBundle, TextAvatarCreationPageParams, TextAvatarModel } from '../model/TextAvatarCreationPage/TextAvatarTypes';

@ObservedV2
export class TextAvatarCreationPageViewModel {
  @Trace currentAvatar: TextAvatarModel = defaultMockTextAvatar();
  @Trace selectedTabIndex: number = 0;
  @Trace showColorGrid: boolean = false;
  @Trace textInputEnabled: boolean = true;
  @Trace hasBoundFromViewModel: boolean = false;

  initFromParams(params: TextAvatarCreationPageParams | undefined | null): void {
    // TODO(data-layer): read navigation args textAvatar bundle from AvatarPickerPage.
    if (params?.textAvatar !== undefined) {
      this.currentAvatar = textAvatarFromBundle(params.textAvatar);
    } else {
      this.currentAvatar = defaultMockTextAvatar();
    }
    this.selectTextTab();
    this.hasBoundFromViewModel = true;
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
      text: this.currentAvatar.text,
      color: colorPair,
      databaseId: this.currentAvatar.databaseId,
    };
  }

  setText(raw: string): void {
    const text = trimToAvatarTextLength(raw);
    if (text === this.currentAvatar.text) {
      return;
    }
    this.currentAvatar = {
      text,
      color: this.currentAvatar.color,
      databaseId: this.currentAvatar.databaseId,
    };
  }

  selectTextTab(): void {
    this.selectedTabIndex = 0;
    this.textInputEnabled = true;
    this.showColorGrid = false;
  }

  selectColorTab(): void {
    this.selectedTabIndex = 1;
    this.textInputEnabled = false;
    this.showColorGrid = false;
  }

  onKeyboardHiddenWhileOnColorTab(): void {
    if (this.selectedTabIndex === 1) {
      this.showColorGrid = true;
    }
  }

  previewTextSize(): number {
    const length = this.currentAvatar.text.length;
    if (length <= 1) {
      return 48;
    }
    if (length === 2) {
      return 40;
    }
    return 32;
  }

  resultBundle(): TextAvatarBundle {
    return bundleFromTextAvatar(this.currentAvatar);
  }
}
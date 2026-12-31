import { mockDefaultSelectableAvatars } from '../model/AvatarPickerPage/AvatarPickerMockData';
import {
  AvatarPickerPageParams,
  AvatarPickerSaveMediaPayload,
  AvatarPickerSaveResult,
  PickerAvatar,
  avatarCanDelete,
  avatarsEqual,
  isSaveableAvatar,
  pickerAvatarGridKey,
} from '../model/AvatarPickerPage/AvatarPickerTypes';
import { VectorAvatarResult } from '../model/VectorAvatarCreationPage/AvatarTypes';
import { TextAvatarBundle } from '../model/TextAvatarCreationPage/TextAvatarTypes';

@ObservedV2
export class AvatarPickerPageViewModel {
  @Trace currentAvatar: PickerAvatar | null = null;
  @Trace selectableAvatars: PickerAvatar[] = [];
  @Trace canSave: boolean = false;
  @Trace canClear: boolean = false;
  @Trace isCleared: boolean = false;
  @Trace snackbarVisible: boolean = false;
  @Trace forGroup: boolean = false;

  initFromParams(params: AvatarPickerPageParams | undefined): void {
    this.forGroup = params?.isNewGroup === true || params?.groupId !== undefined;
    this.selectableAvatars = mockDefaultSelectableAvatars(this.forGroup);
  }

  refreshMock(): void {
    this.selectableAvatars = mockDefaultSelectableAvatars(this.forGroup);
    if (this.selectableAvatars.length > 0) {
      const first = this.selectableAvatars[0];
      this.currentAvatar = first;
      this.canSave = isSaveableAvatar(first);
      this.canClear = false;
      this.isCleared = false;
    }
  }

  onClose(): void {
    // handled in page
  }

  onClearAvatar(): void {
    if (!this.canClear || this.selectableAvatars.length === 0) {
      return;
    }
  // TODO(data-layer): reset to repository default avatar for self/group.
    this.currentAvatar = this.selectableAvatars[0];
    this.canSave = true;
    this.canClear = false;
    this.isCleared = true;
  }

  onAvatarSelected(avatar: PickerAvatar): void {
    this.currentAvatar = avatar;
    this.canSave = isSaveableAvatar(avatar);
    this.canClear = true;
    this.isCleared = false;
  }

  onAvatarEditedFromChild(avatar: PickerAvatar): void {
    this.currentAvatar = avatar;
    this.canSave = isSaveableAvatar(avatar);
    this.canClear = true;
    this.isCleared = false;
    this.mergeSelectable(avatar);
  }

  onDeleteAvatar(avatar: PickerAvatar): void {
    if (!avatarCanDelete(avatar)) {
      return;
    }
    // TODO(data-layer): AvatarPickerRepository.delete(avatar)
    this.selectableAvatars = this.selectableAvatars.filter(
      (item) => pickerAvatarGridKey(item) !== pickerAvatarGridKey(avatar),
    );
    if (avatarsEqual(this.currentAvatar, avatar)) {
      this.currentAvatar = this.selectableAvatars[0] ?? null;
      this.canSave = isSaveableAvatar(this.currentAvatar);
    }
  }

  trySave(): AvatarPickerSaveResult | 'busy' | 'failed' {
    if (!this.canSave) {
      return 'busy';
    }
    this.canSave = false;
    if (this.isCleared) {
      return { selectAvatarClear: true };
    }
    if (this.currentAvatar === null) {
      this.canSave = true;
      return 'failed';
    }
    // TODO(data-layer): persistAndCreateMedia then return real Media payload.
    const media: AvatarPickerSaveMediaPayload = {
      kind: this.currentAvatar.kind,
      key: this.currentAvatar.kind === 'vector' ? this.currentAvatar.key : undefined,
    };
    const result: AvatarPickerSaveResult = { selectAvatarMedia: media };
    return result;
  }

  onSaveFailed(): void {
    this.canSave = true;
    this.snackbarVisible = true;
  }

  dismissSnackbar(): void {
    this.snackbarVisible = false;
  }

  vectorFromChildResult(result: VectorAvatarResult): PickerAvatar {
    return {
      kind: 'vector',
      key: result.key,
      colorCode: result.color,
      databaseId: result.databaseId !== undefined ? result.databaseId : 'not_set',
    };
  }

  textFromChildResult(bundle: TextAvatarBundle): PickerAvatar {
    return {
      kind: 'text',
      text: bundle.text,
      colorCode: bundle.color,
      databaseId: bundle.databaseId !== undefined ? bundle.databaseId : 'not_set',
    };
  }

  private mergeSelectable(avatar: PickerAvatar): void {
    const key = pickerAvatarGridKey(avatar);
    const exists = this.selectableAvatars.some((item) => pickerAvatarGridKey(item) === key);
    if (!exists) {
      this.selectableAvatars = [avatar, ...this.selectableAvatars];
    }
  }
}
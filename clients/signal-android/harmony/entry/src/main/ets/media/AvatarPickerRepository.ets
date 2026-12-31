import { SignalStore } from '../preferences/SignalStore';
import { PickerAvatar } from '../pages/model/AvatarPickerPage/AvatarPickerTypes';
import { mockDefaultSelectableAvatars } from '../pages/model/AvatarPickerPage/AvatarPickerMockData';

export class AvatarPickerRepository {
  static loadSelectable(forGroup: boolean): PickerAvatar[] {
    const key = forGroup ? 'avatar.picker.group_ids' : 'avatar.picker.self_ids';
    const raw = SignalStore.get().internal.getStringList(key);
    if (raw.length === 0) {
      return mockDefaultSelectableAvatars(forGroup);
    }
    const defaults = mockDefaultSelectableAvatars(forGroup);
    return defaults;
  }

  static async persistSelection(avatar: PickerAvatar): Promise<boolean> {
    SignalStore.get().internal.appendAvatarSelection(avatar);
    return true;
  }

  static async deleteAvatar(_avatar: PickerAvatar): Promise<void> {
    console.info('[AvatarPickerRepository] delete avatar');
  }
}
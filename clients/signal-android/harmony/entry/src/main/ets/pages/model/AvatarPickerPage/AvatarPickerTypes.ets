export type AvatarDatabaseId = 'do_not_persist' | 'not_set' | number;

export interface VectorPickerAvatar {
  kind: 'vector';
  key: string;
  colorCode: string;
  databaseId: AvatarDatabaseId;
}

export interface PhotoPickerAvatar {
  kind: 'photo';
  uri: string;
  databaseId: AvatarDatabaseId;
}

export interface TextPickerAvatar {
  kind: 'text';
  text: string;
  colorCode: string;
  databaseId: AvatarDatabaseId;
}

export type PickerAvatar = VectorPickerAvatar | PhotoPickerAvatar | TextPickerAvatar;

export interface AvatarPickerPageParams {
  groupId?: string;
  isNewGroup?: boolean;
  groupAvatarMedia?: Record<string, Object>;
}

export interface AvatarPickerSaveMediaPayload {
  kind: string;
  key?: string;
}

export interface AvatarPickerSaveResult {
  selectAvatarMedia?: AvatarPickerSaveMediaPayload;
  selectAvatarClear?: boolean;
}

export function pickerAvatarGridKey(avatar: PickerAvatar): string {
  const idPart = typeof avatar.databaseId === 'number' ? `${avatar.databaseId}` : avatar.databaseId;
  if (avatar.kind === 'vector') {
    return `vector:${idPart}:${avatar.key}`;
  }
  if (avatar.kind === 'photo') {
    return `photo:${idPart}:${avatar.uri}`;
  }
  return `text:${idPart}:${avatar.text}`;
}

export function isSaveableAvatar(avatar: PickerAvatar | null): boolean {
  return avatar !== null && avatar.databaseId !== 'do_not_persist';
}

export function avatarCanDelete(avatar: PickerAvatar): boolean {
  return typeof avatar.databaseId === 'number' &&
    (avatar.kind === 'photo' || avatar.kind === 'text');
}

export function avatarsEqual(a: PickerAvatar | null, b: PickerAvatar | null): boolean {
  if (a === null || b === null) {
    return a === b;
  }
  return pickerAvatarGridKey(a) === pickerAvatarGridKey(b);
}
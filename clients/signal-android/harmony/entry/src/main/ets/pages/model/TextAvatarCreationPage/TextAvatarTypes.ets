import { AvatarColorPair } from '../VectorAvatarCreationPage/AvatarTypes';

export interface TextAvatarModel {
  text: string;
  color: AvatarColorPair;
  databaseId: number | null;
}

export interface TextAvatarBundle {
  text: string;
  color: string;
  databaseId?: number;
}

export const TEXT_AVATAR_RESULT_KEY = 'org.thoughtcrime.securesms.avatar.text.TEXT';

export interface TextAvatarCreationPageParams {
  textAvatar?: TextAvatarBundle;
}
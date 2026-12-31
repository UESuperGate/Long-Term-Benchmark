import { AVATAR_COLOR_LIST } from '../VectorAvatarCreationPage/AvatarsCatalog';
import { AvatarColorPair } from '../VectorAvatarCreationPage/AvatarTypes';
import { TextAvatarBundle, TextAvatarModel } from './TextAvatarTypes';

function pairForCode(code: string): AvatarColorPair {
  const found = AVATAR_COLOR_LIST.find((pair) => pair.code === code);
  return found !== undefined ? found : AVATAR_COLOR_LIST[AVATAR_COLOR_LIST.length - 1];
}

export function defaultMockTextAvatar(): TextAvatarModel {
  // TODO(data-layer): match Avatars.colors.random() when shared catalog is wired.
  const index = Math.floor(Math.random() * AVATAR_COLOR_LIST.length);
  return {
    text: '',
    color: AVATAR_COLOR_LIST[index],
    databaseId: null,
  };
}

export function textAvatarFromBundle(bundle: TextAvatarBundle): TextAvatarModel {
  return {
    text: bundle.text,
    color: pairForCode(bundle.color),
    databaseId: bundle.databaseId !== undefined ? bundle.databaseId : null,
  };
}

export function bundleFromTextAvatar(model: TextAvatarModel): TextAvatarBundle {
  const result: TextAvatarBundle = {
    text: model.text,
    color: model.color.code,
  };
  if (model.databaseId !== null) {
    result.databaseId = model.databaseId;
  }
  return result;
}

/** Approximate EditTextUtil.addGraphemeClusterLimitFilter(..., 3). */
export function trimToAvatarTextLength(raw: string): string {
  const chars = Array.from(raw);
  if (chars.length <= 3) {
    return chars.join('');
  }
  return chars.slice(0, 3).join('');
}
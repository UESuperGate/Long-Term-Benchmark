import { AvatarColorPair, VectorAvatarBundle, VectorAvatarModel } from './AvatarTypes';

const BACKGROUND_BY_CODE: Record<string, number> = {
  'A100': 0xFFE3E3FE,
  'A110': 0xFFDDE7FC,
  'A120': 0xFFD8E8F0,
  'A130': 0xFFCDE4CD,
  'A140': 0xFFEAE0F8,
  'A150': 0xFFF5E3FE,
  'A160': 0xFFF6D8EC,
  'A170': 0xFFF5D7D7,
  'A180': 0xFFFEF5D0,
  'A190': 0xFFEAE6D5,
  'A200': 0xFFD2D2DC,
  'A210': 0xFFD7D7D9,
};

const FOREGROUND_BY_CODE: Record<string, number> = {
  'A100': 0xFF3838F5,
  'A110': 0xFF1251D3,
  'A120': 0xFF086DA0,
  'A130': 0xFF067906,
  'A140': 0xFF661AFF,
  'A150': 0xFF9F00F0,
  'A160': 0xFFB8057C,
  'A170': 0xFFBE0404,
  'A180': 0xFF836B01,
  'A190': 0xFF7D6F40,
  'A200': 0xFF4F4F6D,
  'A210': 0xFF5C5C5C,
};

function pairForCode(code: string): AvatarColorPair {
  const resolved = BACKGROUND_BY_CODE[code] !== undefined ? code : 'A210';
  return {
    code: resolved,
    backgroundColor: BACKGROUND_BY_CODE[resolved],
    foregroundColor: FOREGROUND_BY_CODE[resolved],
  };
}

export const AVATAR_COLOR_LIST: AvatarColorPair[] = [
  'A100', 'A110', 'A120', 'A130', 'A140', 'A150', 'A160', 'A170', 'A180', 'A190', 'A200', 'A210',
].map((code) => pairForCode(code));

function drawableMediaNameForKey(key: string): string | undefined {
  switch (key) {
    case 'avatar_abstract_01': return 'ic_avatar_abstract_01';
    case 'avatar_abstract_02': return 'ic_avatar_abstract_02';
    case 'avatar_abstract_03': return 'ic_avatar_abstract_03';
    case 'avatar_cat': return 'ic_avatar_cat';
    case 'avatar_dog': return 'ic_avatar_dog';
    case 'avatar_fox': return 'ic_avatar_fox';
    case 'avatar_tucan': return 'ic_avatar_tucan';
    case 'avatar_sloth': return 'ic_avatar_sloth';
    case 'avatar_dinosaur': return 'ic_avatar_dinosour';
    case 'avatar_pig': return 'ic_avatar_pig';
    case 'avatar_incognito': return 'ic_avatar_incognito';
    case 'avatar_ghost': return 'ic_avatar_ghost';
    case 'avatar_heart': return 'ic_avatar_heart';
    case 'avatar_house': return 'ic_avatar_house';
    case 'avatar_melon': return 'ic_avatar_melon';
    case 'avatar_drink': return 'ic_avatar_drink';
    case 'avatar_celebration': return 'ic_avatar_celebration';
    case 'avatar_balloon': return 'ic_avatar_balloon';
    case 'avatar_book': return 'ic_avatar_book';
    case 'avatar_briefcase': return 'ic_avatar_briefcase';
    case 'avatar_sunset': return 'ic_avatar_sunset';
    case 'avatar_surfboard': return 'ic_avatar_surfboard';
    case 'avatar_soccerball': return 'ic_avatar_soccerball';
    case 'avatar_football': return 'ic_avatar_football';
    default: return undefined;
  }
}

export function vectorAvatarFromBundle(bundle: VectorAvatarBundle): VectorAvatarModel {
  return {
    key: bundle.key,
    color: pairForCode(bundle.color),
    databaseId: bundle.databaseId !== undefined ? bundle.databaseId : null,
  };
}

export function bundleFromVectorAvatar(model: VectorAvatarModel): VectorAvatarBundle {
  const result: VectorAvatarBundle = {
    key: model.key,
    color: model.color.code,
  };
  if (model.databaseId !== null) {
    result.databaseId = model.databaseId;
  }
  return result;
}

export function defaultMockVectorAvatar(): VectorAvatarModel {
  return {
    key: 'avatar_abstract_01',
    color: pairForCode('A130'),
    databaseId: null,
  };
}

export function resolveVectorDrawableMedia(key: string): Resource | null {
  const mediaName = drawableMediaNameForKey(key);
  if (mediaName === undefined) {
    return null;
  }
  // TODO(data-layer): centralize avatar drawable lookup when shared Avatars model lands.
  switch (mediaName) {
    case 'ic_avatar_abstract_01':
      return $r('app.media.ic_avatar_abstract_01');
    case 'ic_avatar_abstract_02':
      return $r('app.media.ic_avatar_abstract_02');
    case 'ic_avatar_abstract_03':
      return $r('app.media.ic_avatar_abstract_03');
    case 'ic_avatar_cat':
      return $r('app.media.ic_avatar_cat');
    case 'ic_avatar_dog':
      return $r('app.media.ic_avatar_dog');
    case 'ic_avatar_fox':
      return $r('app.media.ic_avatar_fox');
    case 'ic_avatar_tucan':
      return $r('app.media.ic_avatar_tucan');
    case 'ic_avatar_sloth':
      return $r('app.media.ic_avatar_sloth');
    case 'ic_avatar_dinosour':
      return $r('app.media.ic_avatar_dinosour');
    case 'ic_avatar_pig':
      return $r('app.media.ic_avatar_pig');
    case 'ic_avatar_incognito':
      return $r('app.media.ic_avatar_incognito');
    case 'ic_avatar_ghost':
      return $r('app.media.ic_avatar_ghost');
    case 'ic_avatar_heart':
      return $r('app.media.ic_avatar_heart');
    case 'ic_avatar_house':
      return $r('app.media.ic_avatar_house');
    case 'ic_avatar_melon':
      return $r('app.media.ic_avatar_melon');
    case 'ic_avatar_drink':
      return $r('app.media.ic_avatar_drink');
    case 'ic_avatar_celebration':
      return $r('app.media.ic_avatar_celebration');
    case 'ic_avatar_balloon':
      return $r('app.media.ic_avatar_balloon');
    case 'ic_avatar_book':
      return $r('app.media.ic_avatar_book');
    case 'ic_avatar_briefcase':
      return $r('app.media.ic_avatar_briefcase');
    case 'ic_avatar_sunset':
      return $r('app.media.ic_avatar_sunset');
    case 'ic_avatar_surfboard':
      return $r('app.media.ic_avatar_surfboard');
    case 'ic_avatar_soccerball':
      return $r('app.media.ic_avatar_soccerball');
    case 'ic_avatar_football':
      return $r('app.media.ic_avatar_football');
    default:
      return null;
  }
}

export function backgroundColorStringForCode(code: string): string {
  const pair = pairForCode(code);
  const hex = (pair.backgroundColor >>> 0).toString(16).padStart(8, '0');
  return `#${hex.substring(2)}`;
}

export function foregroundColorStringForCode(code: string): string {
  const pair = pairForCode(code);
  const hex = (pair.foregroundColor >>> 0).toString(16).padStart(8, '0');
  return `#${hex.substring(2)}`;
}

export function backgroundColorResourceForCode(code: string): ResourceColor {
  return backgroundColorStringForCode(code);
}
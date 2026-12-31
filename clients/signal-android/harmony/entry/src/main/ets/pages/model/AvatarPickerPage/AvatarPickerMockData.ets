import { PickerAvatar, VectorPickerAvatar } from './AvatarPickerTypes';

const SELF_DEFAULTS: Array<[string, string]> = [
  ['avatar_abstract_01', 'A130'],
  ['avatar_abstract_02', 'A120'],
  ['avatar_abstract_03', 'A170'],
  ['avatar_cat', 'A190'],
  ['avatar_dog', 'A140'],
  ['avatar_fox', 'A190'],
  ['avatar_tucan', 'A120'],
  ['avatar_sloth', 'A160'],
  ['avatar_dinosaur', 'A130'],
  ['avatar_pig', 'A180'],
  ['avatar_incognito', 'A210'],
  ['avatar_ghost', 'A100'],
];

const GROUP_DEFAULTS: Array<[string, string]> = [
  ['avatar_heart', 'A180'],
  ['avatar_house', 'A120'],
  ['avatar_melon', 'A110'],
  ['avatar_drink', 'A170'],
  ['avatar_celebration', 'A100'],
  ['avatar_balloon', 'A210'],
  ['avatar_book', 'A100'],
  ['avatar_briefcase', 'A180'],
  ['avatar_sunset', 'A120'],
  ['avatar_surfboard', 'A110'],
  ['avatar_soccerball', 'A130'],
  ['avatar_football', 'A210'],
];

function vectorEntry(key: string, colorCode: string): VectorPickerAvatar {
  return { kind: 'vector', key, colorCode, databaseId: 'not_set' };
}

// TODO(data-layer): load persisted avatars and profile photo from AvatarPickerRepository.
export function mockDefaultSelectableAvatars(forGroup: boolean): PickerAvatar[] {
  const table = forGroup ? GROUP_DEFAULTS : SELF_DEFAULTS;
  return table.map((entry: string[]) => vectorEntry(entry[0], entry[1]));
}
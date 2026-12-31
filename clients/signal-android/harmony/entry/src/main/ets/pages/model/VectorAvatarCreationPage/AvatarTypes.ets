export interface AvatarColorPair {
  backgroundColor: number;
  foregroundColor: number;
  code: string;
}

export interface VectorAvatarModel {
  key: string;
  color: AvatarColorPair;
  databaseId: number | null;
}

export interface VectorAvatarBundle {
  key: string;
  color: string;
  databaseId?: number;
}

export interface VectorAvatarCreationPageParams {
  vectorAvatar?: VectorAvatarBundle;
}

export interface VectorAvatarResult {
  key: string;
  color: string;
  databaseId?: number;
}

export interface AvatarColorItemModel {
  color: AvatarColorPair;
  selected: boolean;
}
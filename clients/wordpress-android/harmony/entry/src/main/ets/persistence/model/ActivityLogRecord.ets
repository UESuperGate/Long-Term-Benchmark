export interface ActivityLogActorRecord {
  displayName: string;
  role: string;
  avatarUrl: string;
  actorType: string;
  wpcomUserId: number;
}

export interface ActivityLogFormattableRange {
  start: number;
  end: number;
  url?: string;
  type?: string;
}

export interface ActivityLogRecord {
  localSiteId: number;
  remoteSiteId: number;
  activityId: string;
  summary: string;
  text: string;
  formattableJson: string;
  name: string;
  type: string;
  gridicon: string;
  status: string;
  rewindable: boolean;
  rewindId: string;
  publishedMs: number;
  discarded: boolean;
  displayName: string;
  actorType: string;
  wpcomUserId: number;
  avatarUrl: string;
  role: string;
}

export interface ActivityLogTypeCount {
  key: string;
  name: string;
  count: number;
}
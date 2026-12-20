// Ported from io.element.android.{features.createroom, features.invite, features.joinroom, features.leaveroom, features.roomaliasresolver, features.roomdetails, features.roomdirectory, features.viewfolder, libraries.roomselect, libraries.usersearch}
// Source boundary: Element X Android v0.5.0 (5a2d19f7f25f).

export interface CreateRoomInput {
  name: string;
  topic: string;
  isEncrypted: boolean;
  isDirect: boolean;
  visibility: 'private' | 'public';
  invitedUserIds: string[];
}

export interface RoomDirectoryEntry {
  roomId: string;
  canonicalAlias: string;
  name: string;
  topic: string;
  numJoinedMembers: number;
  worldReadable: boolean;
}

export function validateCreateRoomInput(input: CreateRoomInput): string | null {
  if (!input.name.trim() && !input.isDirect) {
    return 'Enter a room name';
  }
  if (input.isDirect && input.invitedUserIds.length === 0) {
    return 'Select a user to invite';
  }
  return null;
}

export function normalizeMatrixRoomAlias(rawAlias: string, defaultServerName: string = 'matrix.org'): string {
  const clean = rawAlias.trim();
  if (!clean) {
    return '';
  }
  const withHash = clean.startsWith('#') || clean.startsWith('!') ? clean : '#' + clean;
  if (withHash.includes(':')) {
    return withHash;
  }
  return withHash + ':' + defaultServerName;
}

export function filterRoomDirectory(entries: RoomDirectoryEntry[], query: string): RoomDirectoryEntry[] {
  const q = query.trim().toLowerCase();
  if (!q) {
    return entries.slice();
  }
  return entries.filter((entry: RoomDirectoryEntry) =>
    (entry.name + ' ' + entry.canonicalAlias + ' ' + entry.topic).toLowerCase().includes(q)
  );
}

export function filterMatrixUserSearch(userIds: string[], query: string): string[] {
  const q = query.trim().toLowerCase();
  if (!q) {
    return userIds.slice();
  }
  return userIds.filter((uid: string) => uid.toLowerCase().includes(q));
}

import type { ClientState } from './FullClient';
import { Action } from './ClientAction';
import { applyChat, ensureChat, visibleMedia, ChatMessage } from './Chats';

export class Contact {
  id: string = '';
  name: string = '';
  nickname: string = '';
  note: string = '';
  blocked: boolean = false;
  safety: string = '';
  comparison: string = '';
  verified: boolean = false;
  hiddenStory: boolean = false;
  mutedStory: boolean = false;
}

export class Group {
  id: string = '';
  title: string = '';
  members: string[] = [];
  admins: string[] = [];
  pending: string[] = [];
  inviteToken: string = '';
  inviteEnabled: boolean = false;
  approval: boolean = true;
  announcement: boolean = false;
  blocked: boolean = false;
  serial: number = 0;
}

export class StoryList {
  id: string = '';
  title: string = '';
  members: string[] = [];
}

export class Story {
  id: string = '';
  author: string = '';
  audience: string = 'my';
  target: string = '';
  body: string = '';
  media: string = '';
  created: number = 0;
  expires: number = 0;
  allowed: string[] = [];
  views: string[] = [];
  reactions: string[] = [];
}

export class Appearance {
  wallpaper: string = '#F5F5F0';
  color: string = '#315A4E';
}

export class ChatAppearance {
  thread: string = '';
  wallpaper: string = '';
  color: string = '';
}

export class PublicProfile {
  name: string = '';
  bio: string = '';
  number: string = '';
  avatarText: string = '';
  avatarColor: string = '#315A4E';
  badge: boolean = false;
}

export class PeopleState {
  contacts: Contact[] = [];
  groups: Group[] = [];
  stories: Story[] = [];
  storyLists: StoryList[] = [];
  storyExcluded: string[] = [];
  profileName: string = '';
  bio: string = '';
  avatarKind: string = 'builder';
  avatarText: string = '';
  avatarColor: string = '#315A4E';
  avatarPhoto: string = '';
  badgeOwned: boolean = false;
  badgeShown: boolean = false;
  appearance: Appearance = new Appearance();
  chatAppearances: ChatAppearance[] = [];
}

function contains(values: string[], value: string): boolean { return values.indexOf(value) >= 0; }
function remove(values: string[], value: string): void {
  const at = values.indexOf(value);
  if (at >= 0) values.splice(at, 1);
}
function add(values: string[], value: string): void { if (!contains(values, value)) values.push(value); }
function contact(s: ClientState, id: string): Contact | null {
  for (const item of s.people.contacts) if (item.id === id) return item;
  return null;
}
function group(s: ClientState, id: string): Group | null {
  for (const item of s.people.groups) if (item.id === id) return item;
  return null;
}
function story(s: ClientState, id: string): Story | null {
  for (const item of s.people.stories) if (item.id === id) return item;
  return null;
}
function list(s: ClientState, id: string): StoryList | null {
  for (const item of s.people.storyLists) if (item.id === id) return item;
  return null;
}
function requiredContact(s: ClientState, id: string): Contact {
  const item = contact(s, id);
  if (!item || item.blocked) throw new Error('Contact unavailable');
  return item;
}
function requiredGroup(s: ClientState, id: string): Group {
  const item = group(s, id);
  if (!item || item.blocked || !contains(item.members, s.owner)) throw new Error('Group unavailable');
  return item;
}
function admin(s: ClientState, item: Group): void {
  if (!contains(item.admins, s.owner)) throw new Error('Administrator required');
}
function peerAllowed(s: ClientState): void {
  if (s.remote) throw new Error('Controlled peer unavailable in remote mode');
}
function validColor(value: string): boolean {
  if (value.length !== 7 || value.charAt(0) !== '#') return false;
  for (let i = 1; i < value.length; i++) {
    const c = value.charAt(i);
    if ('0123456789ABCDEFabcdef'.indexOf(c) < 0) return false;
  }
  return true;
}
function key(s: ClientState, prefix: string, now: number): string {
  return prefix + ':' + s.owner + ':' + now.toString() + ':' + s.rev.toString();
}

export function seedPeople(s: ClientState, contacts: string[]): void {
  ensureChat(s, 'self', 'Note to Self');
  for (const id of contacts) {
    if (!id || id === s.owner || id === 'self' || contact(s, id)) continue;
    const item = new Contact();
    item.id = id;
    item.name = id;
    item.safety = 'safety:' + s.owner + ':' + id;
    s.people.contacts.push(item);
    ensureChat(s, id, id);
  }
}

export function isBlocked(s: ClientState, thread: string): boolean {
  const item = group(s, thread);
  if (item) return item.blocked || !contains(item.members, s.owner);
  const person = contact(s, thread);
  return person !== null && person.blocked;
}

export function canPost(s: ClientState, thread: string): boolean {
  if (thread === 'self') return true;
  const item = group(s, thread);
  if (item) return !item.blocked && contains(item.members, s.owner) &&
    (!item.announcement || contains(item.admins, s.owner));
  const person = contact(s, thread);
  return person !== null && !person.blocked;
}

export function canReadGroup(s: ClientState, id: string): boolean {
  const item = group(s, id);
  return item !== null && !item.blocked && contains(item.members, s.owner);
}

export function peopleAppearance(s: ClientState, thread: string): Appearance {
  const result = new Appearance();
  result.wallpaper = s.people.appearance.wallpaper;
  result.color = s.people.appearance.color;
  for (const item of s.people.chatAppearances) {
    if (item.thread === thread) {
      if (item.wallpaper) result.wallpaper = item.wallpaper;
      if (item.color) result.color = item.color;
      break;
    }
  }
  return result;
}

export function storyVisibleTo(s: ClientState, item: Story, viewer: string, now: number): boolean {
  if (now >= item.expires || item.created > now || item.author === '') return false;
  if (viewer === s.owner && contact(s, item.author)?.blocked) return false;
  if (item.author === s.owner && contact(s, viewer)?.blocked) return false;
  if (item.audience === 'group') {
    const g = group(s, item.target);
    return g !== null && !g.blocked && contains(g.members, item.author) &&
      contains(g.members, viewer) && (viewer === item.author || contains(item.allowed, viewer));
  }
  if (viewer === item.author) return true;
  return contains(item.allowed, viewer);
}

export function visibleStories(s: ClientState, now: number, includeHidden: boolean = false): Story[] {
  const result: Story[] = [];
  for (const item of s.people.stories) {
    if (!storyVisibleTo(s, item, s.owner, now)) continue;
    const author = contact(s, item.author);
    if (!includeHidden && author !== null && author.hiddenStory) continue;
    result.push(item);
  }
  return result;
}

export function groupMedia(s: ClientState, id: string, now: number): ChatMessage[] {
  if (!canReadGroup(s, id)) return [];
  return visibleMedia(s, id, now);
}

// Controlled local projection of what a known, unblocked peer may see.
export function publicProfile(s: ClientState, viewer: string, ownNumber: string): PublicProfile | null {
  const peer = contact(s, viewer);
  if (!peer || peer.blocked || viewer === s.owner) return null;
  const result = new PublicProfile();
  result.name = s.people.profileName;
  result.bio = s.people.bio;
  result.number = s.settings.numberVisible ? ownNumber : '';
  result.avatarText = s.people.avatarText;
  result.avatarColor = s.people.avatarColor;
  result.badge = s.people.badgeOwned && s.people.badgeShown;
  return result;
}

export function applyPeople(s: ClientState, a: Action, now: number): void {
  const kind = a.kind;
  if (kind === 'people.group.create') {
    if (!a.text.trim()) throw new Error('Group title required');
    const g = new Group();
    g.id = key(s, 'group', now);
    g.title = a.text.trim();
    add(g.members, s.owner);
    add(g.admins, s.owner);
    for (const id of a.items) { requiredContact(s, id); add(g.members, id); }
    s.people.groups.push(g);
    ensureChat(s, g.id, g.title);
    return;
  }
  if (kind === 'people.block' || kind === 'people.unblock') {
    const g = group(s, a.target);
    if (g) { g.blocked = kind === 'people.block'; return; }
    let c = contact(s, a.target);
    if (!c && kind === 'people.block') {
      for (const thread of s.chats.threads) {
        if (thread.id === a.target && a.target !== 'self') {
          c = new Contact();
          c.id = thread.id;
          c.name = thread.title;
          c.safety = 'safety:' + s.owner + ':' + c.id;
          s.people.contacts.push(c);
          break;
        }
      }
    }
    if (!c) throw new Error('Unknown contact');
    c.blocked = kind === 'people.block';
    if (c.blocked) c.verified = false;
    return;
  }
  if (kind === 'people.contact.edit') {
    const c = requiredContact(s, a.target);
    c.nickname = a.text.trim();
    c.note = a.extra;
    ensureChat(s, c.id, c.nickname || c.name);
    return;
  }
  if (kind === 'people.contact.compare') {
    const c = requiredContact(s, a.target);
    c.comparison = a.text === c.safety ? 'match' : 'mismatch';
    c.verified = false;
    return;
  }
  if (kind === 'people.contact.verify') {
    const c = requiredContact(s, a.target);
    if (c.comparison !== 'match') throw new Error('Matching comparison required');
    c.verified = true;
    return;
  }
  if (kind === 'people.contact.share') {
    const source = requiredContact(s, a.target);
    requiredContact(s, a.id);
    // Only the public display name and identifier enter the conversation.
    applyChat(s, new Action('chat.send', a.id, '', 'Contact: ' + (source.nickname || source.name) + ' (' + source.id + ')'), now);
    return;
  }
  if (kind === 'people.group.add' || kind === 'people.group.remove' ||
      kind === 'people.group.promote' || kind === 'people.group.demote') {
    const g = requiredGroup(s, a.target);
    admin(s, g);
    if (kind === 'people.group.add') {
      requiredContact(s, a.id);
      add(g.members, a.id);
    } else if (kind === 'people.group.remove') {
      if (a.id === s.owner) throw new Error('Use leave to remove yourself');
      remove(g.members, a.id);
      remove(g.admins, a.id);
      remove(g.pending, a.id);
    } else if (kind === 'people.group.promote') {
      if (!contains(g.members, a.id)) throw new Error('Member required');
      add(g.admins, a.id);
    } else {
      if (a.id === s.owner && g.admins.length === 1) throw new Error('Last administrator');
      remove(g.admins, a.id);
    }
    return;
  }
  if (kind === 'people.group.invite' || kind === 'people.group.reset' ||
      kind === 'people.group.revoke' || kind === 'people.group.approval' ||
      kind === 'people.group.announcement') {
    const g = requiredGroup(s, a.target);
    admin(s, g);
    if (kind === 'people.group.invite' || kind === 'people.group.reset') {
      g.serial++;
      g.inviteToken = g.id + ':' + g.serial.toString();
      g.inviteEnabled = true;
    }
    if (kind === 'people.group.revoke') { g.inviteEnabled = false; g.inviteToken = ''; }
    if (kind === 'people.group.approval') g.approval = a.value !== 0;
    if (kind === 'people.group.announcement') g.announcement = a.value !== 0;
    return;
  }
  if (kind === 'people.group.request') {
    peerAllowed(s);
    const g = requiredGroup(s, a.target);
    requiredContact(s, a.id);
    if (!g.inviteEnabled || a.extra !== g.inviteToken) throw new Error('Invite invalid');
    if (contains(g.members, a.id)) return;
    if (g.approval) add(g.pending, a.id);
    else add(g.members, a.id);
    return;
  }
  if (kind === 'people.group.approve' || kind === 'people.group.reject') {
    const g = requiredGroup(s, a.target);
    admin(s, g);
    if (!contains(g.pending, a.id)) throw new Error('Request unavailable');
    remove(g.pending, a.id);
    if (kind === 'people.group.approve') add(g.members, a.id);
    return;
  }
  if (kind === 'people.group.leave') {
    const g = requiredGroup(s, a.target);
    if (contains(g.admins, s.owner) && g.admins.length === 1 && g.members.length > 1) throw new Error('Transfer administration first');
    remove(g.members, s.owner);
    remove(g.admins, s.owner);
    return;
  }
  if (kind === 'people.story.list.create') {
    if (!a.text.trim()) throw new Error('List title required');
    const item = new StoryList();
    item.id = key(s, 'audience', now);
    item.title = a.text.trim();
    for (const id of a.items) { requiredContact(s, id); add(item.members, id); }
    s.people.storyLists.push(item);
    return;
  }
  if (kind === 'people.story.exclude') {
    requiredContact(s, a.target);
    if (a.value !== 0) add(s.people.storyExcluded, a.target);
    else remove(s.people.storyExcluded, a.target);
    return;
  }
  if (kind === 'people.story.publish') {
    if (!a.text.trim() && !a.extra) throw new Error('Story content required');
    const item = new Story();
    item.id = key(s, 'story', now);
    item.author = s.owner;
    item.audience = a.id || 'my';
    item.target = a.target;
    item.body = a.text;
    item.media = a.extra;
    item.created = now;
    item.expires = now + 86400000;
    if (item.audience === 'group') {
      const g = requiredGroup(s, a.target);
      item.allowed = g.members.slice();
    } else if (item.audience === 'private') {
      const audience = list(s, a.target);
      if (!audience) throw new Error('Private audience unavailable');
      item.allowed = audience.members.slice();
    } else if (item.audience === 'my') {
      for (const c of s.people.contacts) if (!c.blocked && !contains(s.people.storyExcluded, c.id)) add(item.allowed, c.id);
    } else throw new Error('Unknown audience');
    s.people.stories.push(item);
    return;
  }
  if (kind === 'people.story.peer') {
    peerAllowed(s);
    const c = requiredContact(s, a.target);
    if (!a.text.trim() && !a.extra) throw new Error('Story content required');
    const item = new Story();
    item.id = key(s, 'peer-story', now);
    item.author = c.id;
    item.body = a.text;
    item.media = a.extra;
    item.created = now;
    item.expires = now + 86400000;
    item.allowed.push(s.owner);
    s.people.stories.push(item);
    return;
  }
  if (kind === 'people.story.view' || kind === 'people.story.react' || kind === 'people.story.reply') {
    const item = story(s, a.target);
    if (!item || !storyVisibleTo(s, item, s.owner, now)) throw new Error('Story unavailable');
    if (kind === 'people.story.view') { add(item.views, s.owner); return; }
    if (item.author === s.owner) throw new Error('Own story');
    if (kind === 'people.story.react') { add(item.reactions, s.owner + ':' + (a.text || '❤️')); return; }
    if (!a.text.trim()) throw new Error('Reply required');
    applyChat(s, new Action('chat.send', item.author, '', a.text), now);
    return;
  }
  if (kind === 'people.story.peer.view') {
    peerAllowed(s);
    const item = story(s, a.target);
    requiredContact(s, a.id);
    if (!item || !storyVisibleTo(s, item, a.id, now)) throw new Error('Story unavailable');
    add(item.views, a.id);
    return;
  }
  if (kind === 'people.story.hide' || kind === 'people.story.mute') {
    const c = requiredContact(s, a.target);
    if (kind === 'people.story.hide') c.hiddenStory = a.value !== 0;
    else c.mutedStory = a.value !== 0;
    return;
  }
  if (kind === 'people.profile.save') {
    if (!a.text.trim()) throw new Error('Profile name required');
    s.people.profileName = a.text.trim();
    s.people.bio = a.extra;
    return;
  }
  if (kind === 'people.profile.avatar') {
    if (a.id === 'builder') {
      if (!validColor(a.extra) || !a.text.trim()) throw new Error('Avatar details required');
      s.people.avatarText = a.text.trim().substring(0, 2);
      s.people.avatarColor = a.extra;
      s.people.avatarPhoto = '';
      s.people.avatarKind = 'builder';
    } else if (a.id === 'photo' && a.extra) {
      s.people.avatarPhoto = a.extra;
      s.people.avatarKind = 'photo';
    } else throw new Error('Avatar unavailable');
    return;
  }
  if (kind === 'people.profile.badge') {
    if (a.value !== 0 && !s.people.badgeOwned) throw new Error('Badge unavailable');
    s.people.badgeShown = a.value !== 0;
    return;
  }
  if (kind === 'people.appearance.global' || kind === 'people.appearance.chat') {
    if (a.text && !validColor(a.text)) throw new Error('Invalid wallpaper color');
    if (a.extra && !validColor(a.extra)) throw new Error('Invalid theme color');
    if (kind === 'people.appearance.global') {
      if (a.text) s.people.appearance.wallpaper = a.text;
      if (a.extra) s.people.appearance.color = a.extra;
    } else {
      if (!canPost(s, a.target)) throw new Error('Conversation unavailable');
      let selected: ChatAppearance | null = null;
      for (const item of s.people.chatAppearances) if (item.thread === a.target) selected = item;
      if (!selected) { selected = new ChatAppearance(); selected.thread = a.target; s.people.chatAppearances.push(selected); }
      if (a.text) selected.wallpaper = a.text;
      if (a.extra) selected.color = a.extra;
    }
    return;
  }
  throw new Error('Unknown people action');
}

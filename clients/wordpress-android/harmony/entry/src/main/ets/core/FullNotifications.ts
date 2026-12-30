import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullScope } from './FullContract';
import { FullContentItem, FullContentPort, emptyContentItem } from './FullContentPort';

export interface FullReminder { day: string; hour: number; minute: number; enabled: boolean; deviceId?: number; }
export interface FullNotificationSettings { comments: boolean; follows: boolean; likes: boolean; prompts: boolean; reminders: FullReminder[]; }
export interface FullLiker { id: string; name: string; url: string; bio: string; }
export interface FullLikerPage { users: FullLiker[]; hasMore: boolean; error: string; }
interface FullLikerResponse { users: FullLiker[]; hasMore: boolean; }

export class FullNotificationsPort extends FullContentPort {
  private settingsValue: FullNotificationSettings = { comments: true, follows: true, likes: true, prompts: true, reminders: [] };
  private settingsSequence: number = 0;
  private settingsOpenSerial: number = 0;
  constructor(controller: FullController) { super(controller, 'notifications'); }
  open(scope: FullScope): void { this.settingsOpenSerial++; this.settingsValue = { comments: true, follows: true, likes: true, prompts: true, reminders: [] }; super.open(scope); void this.restoreSettings(this.settingsOpenSerial); }
  settings(): FullNotificationSettings { return this.settingsValue; }
  can(action: string): boolean { return this.controller.canAction('notifications', action); }
  async likersPage(item: FullContentItem, page: number): Promise<FullLikerPage> {
    const unavailable: FullLikerPage = { users: [], hasMore: false, error: 'Liker profiles are unavailable' };
    if (!this.active() || item.status !== 'likes' || !Number.isInteger(page) || page < 0) return unavailable;
    const scope = this.scopeToken();
    const local = item.likedUsers || [];
    if (local.length > 0) {
      const users: FullLiker[] = [];
      const start = page * 20;
      for (const name of local.slice(start, start + 20)) users.push({ id: name, name: name, url: '', bio: '' });
      return { users: users, hasMore: start + 20 < local.length, error: '' };
    }
    if (!this.controller.isRemote()) return unavailable;
    const result = await this.controller.read('notification-likers', JSON.stringify({ notificationId: item.id, page: page }));
    if (scope !== this.scopeToken() || (result.phase !== 'ready' && result.phase !== 'empty') || !result.data) {
      return { users: [], hasMore: false, error: result.error || 'Could not load likers' };
    }
    try {
      const parsed = JSON.parse(result.data) as FullLikerResponse;
      if (!Array.isArray(parsed.users) || typeof parsed.hasMore !== 'boolean') return unavailable;
      const users: FullLiker[] = [];
      for (const user of parsed.users) {
        if (!user || typeof user.id !== 'string' || !user.id || typeof user.name !== 'string' ||
          typeof user.url !== 'string' || typeof user.bio !== 'string') return unavailable;
        users.push(user);
      }
      return { users: users, hasMore: parsed.hasMore, error: '' };
    } catch (error) { return unavailable; }
  }
  async addPrompt(question: string): Promise<boolean> {
    if (!question.trim()) return false;
    const item = emptyContentItem(); item.id = 'prompt-' + newFullId(); item.title = question.trim();
    item.body = 'A blogging prompt for this site'; item.status = 'prompt'; item.read = false;
    return this.put(item);
  }
  async addCommentNotice(commentId: string, author: string, body: string): Promise<boolean> {
    const item = emptyContentItem(); item.id = 'notice-' + newFullId(); item.parentId = commentId;
    item.title = author + ' commented'; item.body = body; item.status = 'comments'; item.read = false;
    return this.put(item);
  }
  private async restoreSettings(serial: number): Promise<void> {
    if (!this.active()) return;
    const generation = this.controller.generation();
    const loaded = await this.controller.read('notification-settings', '');
    if (serial !== this.settingsOpenSerial || generation !== this.controller.generation() || !this.active() || loaded.phase !== 'ready' || !loaded.data) return;
    const parsed = JSON.parse(loaded.data) as FullNotificationSettings;
    if (Array.isArray(parsed.reminders) && typeof parsed.comments === 'boolean' &&
      typeof parsed.follows === 'boolean' && typeof parsed.likes === 'boolean' && typeof parsed.prompts === 'boolean') {
      this.settingsValue = parsed;
      if (this.onChanged) this.onChanged();
    }
  }
  async mark(item: FullContentItem, read: boolean): Promise<boolean> {
    if (!this.controller.canAction('notifications', 'read')) return false;
    const latest = this.items().find((row: FullContentItem) => row.id === item.id);
    if (!latest) return false;
    const next = JSON.parse(JSON.stringify(latest)) as FullContentItem; next.read = read; return this.put(next);
  }
  async like(item: FullContentItem): Promise<boolean> {
    if (!this.controller.canAction('notifications', 'like')) return false;
    const latest = this.items().find((row: FullContentItem) => row.id === item.id);
    if (!latest) return false;
    const next = JSON.parse(JSON.stringify(latest)) as FullContentItem; next.liked = !next.liked;
    next.likeCount = Math.max(0, (next.likeCount || 0) + (next.liked ? 1 : -1));
    return this.put(next);
  }
  async saveSettings(settings: FullNotificationSettings): Promise<boolean> {
    if (!this.active() || !this.controller.canAction('notifications', 'settings')) return false;
    if (!Array.isArray(settings.reminders) || settings.reminders.length > 30) return false;
    for (const item of settings.reminders) {
      if (!['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].includes(item.day) ||
        !Number.isInteger(item.hour) || item.hour < 0 || item.hour > 23 ||
        !Number.isInteger(item.minute) || item.minute < 0 || item.minute > 59 ||
        (item.deviceId !== undefined && (!Number.isSafeInteger(item.deviceId) || item.deviceId < 0))) return false;
    }
    const generation = this.controller.generation();
    try { const result = await this.controller.mutate('notification-settings', 'replace', JSON.stringify(settings), 'settings:' + newFullId() + ':' + (++this.settingsSequence));
      if (generation !== this.controller.generation() || !this.active() || result.phase !== 'ready') return false;
      this.settingsValue = settings; if (this.onChanged) this.onChanged(); return true; }
    catch (error) { return false; }
  }
  async answerPrompt(item: FullContentItem, answer: string): Promise<boolean> {
    if (!this.controller.canAction('notifications', 'prompt') || item.status !== 'prompt' || !answer.trim()) return false;
    const latest = this.items().find((row: FullContentItem) => row.id === item.id);
    if (!latest) return false;
    const next = JSON.parse(JSON.stringify(latest)) as FullContentItem; next.detail = answer.trim(); next.revision++;
    return this.put(next);
  }
}
export function createNotificationsPort(controller: FullController): FullNotificationsPort { return new FullNotificationsPort(controller); }

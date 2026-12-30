import { FullCommentsPort } from '../core/FullComments';
import { FullNotificationsPort, FullNotificationSettings, FullReminder, FullLiker } from '../core/FullNotifications';
import { FullContentItem } from '../core/FullContentPort';
import { FullReminderDevice } from '../platform/FullReminders';
import { common } from '@kit.AbilityKit';

@Component
export struct FullEngagementPanel {
  comments!: FullCommentsPort;
  notifications!: FullNotificationsPort;
  @Prop feature: string = 'comments';
  onBack: () => void = (): void => {};
  onCreatePostDraft: (title: string, body: string) => Promise<boolean> = async (title: string, body: string): Promise<boolean> => false;
  onLikePost: (articleId: string) => Promise<boolean> = async (articleId: string): Promise<boolean> => false;
  @State private revision: number = 0;
  @State private filter: string = 'all';
  @State private search: string = '';
  @State private selected: FullContentItem | null = null;
  @State private draft: string = '';
  @State private editMode: string = 'reply';
  @State private draftAuthor: string = '';
  @State private draftEmail: string = '';
  @State private draftUrl: string = '';
  @State private likerProfile: string = '';
  @State private likerUsers: FullLiker[] = [];
  @State private likerPage: number = 0;
  @State private likerHasMore: boolean = false;
  @State private likerError: string = '';
  @State private permissionDenied: boolean = false;
  @State private message: string = '';
  @State private settingsOpen: boolean = false;
  @State private reminderDay: string = 'Monday';
  @State private reminderHour: string = '09';
  @State private newAuthor: string = '';
  @State private newBody: string = '';
  @State private newArticleId: string = '';
  @State private scopeToken: string = '';
  private changed(): void {
    const token = this.feature + ':' + (this.feature === 'comments' ? this.comments.scopeToken() : this.notifications.scopeToken());
    if (token !== this.scopeToken) {
      this.scopeToken = token; this.filter = 'all'; this.search = ''; this.selected = null;
      this.draft = ''; this.draftAuthor = ''; this.draftEmail = ''; this.draftUrl = '';
      this.editMode = 'reply'; this.likerProfile = ''; this.likerUsers = []; this.likerPage = 0;
      this.likerHasMore = false; this.likerError = ''; this.permissionDenied = false;
      this.message = ''; this.settingsOpen = false; this.newAuthor = ''; this.newBody = ''; this.newArticleId = '';
    } else if (this.selected) {
      const rows = this.feature === 'comments' ? this.comments.items() : this.notifications.items();
      const selectedId = this.selected.id;
      const current = rows.find((item: FullContentItem) => item.id === selectedId);
      if (current) this.selected = current;
    }
    this.revision++;
  }
  aboutToAppear(): void { this.scopeToken = this.feature + ':' + (this.feature === 'comments' ? this.comments.scopeToken() : this.notifications.scopeToken()); this.comments.onChanged = () => this.changed(); this.notifications.onChanged = () => this.changed(); }
  aboutToDisappear(): void { this.comments.onChanged = null; this.notifications.onChanged = null; }
  private rows(): FullContentItem[] { return this.feature === 'comments' ? this.comments.visible() : this.notifications.visible(); }
  private phase(): string { return this.feature === 'comments' ? this.comments.state().load.phase : this.notifications.state().load.phase; }
  private error(): string { return this.feature === 'comments' ? this.comments.state().error || '' : this.notifications.state().error || ''; }
  private chooseFilter(value: string): void { this.filter = value; if (this.feature === 'comments') this.comments.setFilter(value); else this.notifications.setFilter(value); }
  private searchFor(value: string): void { this.search = value; if (this.feature === 'comments') this.comments.setSearch(value); else this.notifications.setSearch(value); }
  private async moderate(status: string): Promise<void> {
    const ids = this.selected ? [this.selected.id] : this.comments.selected();
    const result = await this.comments.moderateBatch(ids, status);
    this.message = result.changed.length + ' updated' + (result.failed.length ? ', ' + result.failed.length + ' failed' : '');
    if (result.changed.length && !result.failed.length) this.selected = null;
  }
  private async submitReply(): Promise<void> {
    if (!this.selected || !this.draft.trim()) { this.message = 'Write a reply first'; return; }
    const saved = await this.comments.reply(this.selected, this.draft);
    this.message = saved ? 'Reply saved' : this.comments.state().error || 'Could not send reply';
    if (saved) { this.draft = ''; void this.comments.saveDraft(this.selected.id, 'reply', '', '', '', ''); }
  }
  private async submitEdit(): Promise<void> {
    if (!this.selected || !this.draft.trim()) { this.message = 'Write a comment first'; return; }
    const saved = await this.comments.edit(this.selected, this.draft, this.draftAuthor, this.draftEmail, this.draftUrl);
    this.message = saved ? 'Comment updated' : this.comments.state().error || 'Could not update comment';
    if (saved) { void this.comments.saveDraft(this.selected.id, 'edit', '', '', '', ''); this.selected = null; }
  }
  private async answer(): Promise<void> {
    if (!this.selected) return;
    if (this.selected.status !== 'prompt' || !this.notifications.can('prompt') || !this.selected.title.trim()) {
      this.message = 'This prompt is unavailable'; return;
    }
    if (!this.draft.trim()) { this.message = 'Write an answer first'; return; }
    let saved = false;
    try { saved = await this.onCreatePostDraft(this.selected.title, this.draft.trim()); } catch (error) { saved = false; }
    this.message = saved ? 'Post draft opened' : 'Could not create a post draft';
    if (saved) { void this.notifications.answerPrompt(this.selected, this.draft); this.draft = ''; }
  }
  private async replyToNotification(): Promise<void> {
    const selected = this.selected;
    if (!selected || !selected.parentId || !this.draft.trim()) return;
    const comment = this.comments.items().find((item: FullContentItem) => item.id === selected.parentId);
    if (!comment) { this.message = 'Original comment is unavailable'; return; }
    const saved = await this.comments.reply(comment, this.draft);
    this.message = saved ? 'Reply saved' : this.comments.state().error || 'Could not reply';
    if (saved) this.draft = '';
  }
  private async likeNotification(): Promise<void> {
    const selected = this.selected;
    if (!selected) return;
    if (selected.parentId) {
      const comment = this.comments.items().find((item: FullContentItem) => item.id === selected.parentId);
      if (!comment) { this.message = 'Original comment is unavailable'; return; }
      if (!await this.comments.like(comment)) { this.message = 'Could not update comment like'; return; }
      this.message = await this.notifications.like(selected) ? 'Comment like updated' : 'Comment like updated; notice could not sync';
      return;
    }
    if (selected.articleId) {
      let saved = false;
      try { saved = await this.onLikePost(selected.articleId); } catch (error) { saved = false; }
      if (!saved) { this.message = 'Post is unavailable or like failed'; return; }
      this.message = await this.notifications.like(selected) ? 'Post like updated' : 'Post like updated; notice could not sync';
      return;
    }
    this.message = 'Linked post or comment is unavailable';
  }
  private async loadLikers(page: number): Promise<void> {
    const selected = this.selected;
    if (!selected || selected.status !== 'likes') return;
    const token = this.notifications.scopeToken();
    const result = await this.notifications.likersPage(selected, page);
    if (token !== this.notifications.scopeToken() || !this.selected || this.selected.id !== selected.id) return;
    this.likerError = result.error;
    if (!result.error) {
      this.likerUsers = page === 0 ? result.users : this.likerUsers.concat(result.users);
      this.likerPage = page; this.likerHasMore = result.hasMore;
    }
  }
  private openNotification(item: FullContentItem): void {
    this.selected = item; this.draft = ''; this.likerProfile = ''; this.likerUsers = [];
    this.likerPage = 0; this.likerHasMore = false; this.likerError = '';
    if (!item.read) void this.notifications.mark(item, true);
    if (item.status === 'likes') void this.loadLikers(0);
  }
  private async moderateNotice(status: string): Promise<void> {
    const selected = this.selected;
    if (!selected || !selected.parentId) return;
    const comment = this.comments.items().find((item: FullContentItem) => item.id === selected.parentId);
    if (!comment) { this.message = 'Original comment is unavailable'; return; }
    this.message = await this.comments.moderate([comment.id], status) ? 'Comment updated' : 'Could not moderate comment';
  }
  private reminderBusy: boolean = false;
  private async saveReminder(): Promise<void> {
    if (this.reminderBusy) return;
    this.reminderBusy = true;
    try { await this.replaceReminder(); }
    finally { this.reminderBusy = false; }
  }
  private async replaceReminder(): Promise<void> {
    const scope = this.notifications.scopeToken();
    const hour = Number(this.reminderHour);
    const days: string[] = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    const day = days.indexOf(this.reminderDay.trim());
    if (day < 0 || !Number.isInteger(hour) || hour < 0 || hour > 23) { this.message = 'Choose a weekday and hour from 0 to 23'; return; }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!await FullReminderDevice.ensureNotifications(context)) {
      this.permissionDenied = true; this.message = 'Notifications are disabled. Enable them in settings.'; return;
    }
    if (scope !== this.notifications.scopeToken()) return;
    this.permissionDenied = false;
    const before = this.notifications.settings();
    const settings = JSON.parse(JSON.stringify(this.notifications.settings())) as FullNotificationSettings;
    const old = settings.reminders.find((item: FullReminder) => item.day === this.reminderDay);
    let deviceId = -1;
    try {
      deviceId = await FullReminderDevice.schedule(day + 1, hour, 0, 'Writing reminder');
      if (scope !== this.notifications.scopeToken()) { await FullReminderDevice.cancel(deviceId); return; }
      if (old) settings.reminders = settings.reminders.filter((item: FullReminder) => item !== old);
      settings.reminders.push({ day: this.reminderDay, hour: hour, minute: 0, enabled: true, deviceId: deviceId });
      if (!await this.notifications.saveSettings(settings)) {
        await FullReminderDevice.cancel(deviceId);
        this.message = 'Could not save reminder';
        return;
      }
      if (old && old.deviceId !== undefined) {
        try { await FullReminderDevice.cancel(old.deviceId); }
        catch (error) {
          if (scope === this.notifications.scopeToken() && await this.notifications.saveSettings(before)) {
            await FullReminderDevice.cancel(deviceId);
            this.message = 'Could not replace existing reminder';
          } else this.message = 'Check device reminders. Both schedules may be active.';
          return;
        }
      }
      this.message = 'Weekly reminder scheduled';
    } catch (error) { this.message = 'Could not schedule reminder'; }
  }
  private async disableReminder(item: FullReminder): Promise<void> {
    if (item.deviceId === undefined) { this.message = 'Reminder has no device schedule to cancel'; return; }
    if (this.reminderBusy) return;
    this.reminderBusy = true;
    const scope = this.notifications.scopeToken();
    const before = this.notifications.settings();
    try {
      const settings = JSON.parse(JSON.stringify(this.notifications.settings())) as FullNotificationSettings;
      settings.reminders = settings.reminders.filter((entry: FullReminder) => entry.deviceId !== item.deviceId);
      if (!await this.notifications.saveSettings(settings)) { this.message = 'Reminder remains enabled'; return; }
      await FullReminderDevice.cancel(item.deviceId);
      this.message = 'Reminder disabled';
    } catch (error) {
      if (scope === this.notifications.scopeToken()) await this.notifications.saveSettings(before);
      this.message = 'Could not cancel reminder. Check device schedules.';
    } finally { this.reminderBusy = false; }
  }
  private async openNotificationSettings(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.message = await FullReminderDevice.openSettings(context) ? 'Check notification access in settings' : 'Could not open settings';
  }
  private openComment(item: FullContentItem): void {
    this.selected = item; this.editMode = 'reply'; this.likerProfile = '';
    const saved = this.comments.draft(item.id, 'reply'); this.draft = saved ? saved.body : '';
    this.draftAuthor = item.author; this.draftEmail = item.authorEmail || ''; this.draftUrl = item.authorUrl || '';
  }
  private parentBody(id: string): string {
    const parent = this.comments.items().find((item: FullContentItem) => item.id === id);
    return parent ? parent.body : 'Unavailable';
  }
  private setEditMode(mode: string): void {
    if (!this.selected) return;
    this.editMode = mode;
    const saved = this.comments.draft(this.selected.id, mode);
    this.draft = saved ? saved.body : mode === 'edit' ? this.selected.body : '';
    this.draftAuthor = saved ? saved.author : this.selected.author;
    this.draftEmail = saved ? saved.email : this.selected.authorEmail || '';
    this.draftUrl = saved ? saved.url : this.selected.authorUrl || '';
  }
  private persistDraft(): void {
    if (this.feature !== 'comments' || !this.selected) return;
    void this.comments.saveDraft(this.selected.id, this.editMode, this.draft, this.draftAuthor, this.draftEmail, this.draftUrl);
  }
  private closeDetail(): void {
    if (this.feature === 'comments' && this.selected && this.editMode === 'edit' &&
      this.draft !== this.selected.body) {
      AlertDialog.show({ title: 'Leave edit?', message: 'Keep this edit as a draft?',
        primaryButton: { value: 'Keep draft', action: (): void => { this.persistDraft(); this.selected = null; } },
        secondaryButton: { value: 'Discard', action: (): void => { if (this.selected) void this.comments.saveDraft(this.selected.id, 'edit', '', '', '', ''); this.selected = null; } } });
      return;
    }
    this.selected = null;
  }
  private async setSetting(kind: string, value: boolean): Promise<void> {
    const settings = JSON.parse(JSON.stringify(this.notifications.settings())) as FullNotificationSettings;
    if (kind === 'comments') settings.comments = value;
    if (kind === 'follows') settings.follows = value;
    if (kind === 'likes') settings.likes = value;
    if (kind === 'prompts') settings.prompts = value;
    this.message = await this.notifications.saveSettings(settings) ? 'Preferences saved' : 'Could not save preferences';
  }
  build() {
    Column() {
      Row() {
        Button('‹ Back').type(ButtonType.Normal).backgroundColor('#E8F2F8').fontColor('#006AA6').onClick(() => { if (this.selected) this.closeDetail(); else if (this.settingsOpen) this.settingsOpen = false; else this.onBack(); })
        Text(this.feature === 'comments' ? 'Comments' : 'Notifications').fontSize(23).fontWeight(FontWeight.Bold).fontColor('#1D2327').margin({ left: 12 }).layoutWeight(1)
        if (this.feature === 'notifications' && this.notifications.can('settings')) Button('Settings').onClick(() => { this.settingsOpen = !this.settingsOpen; })
      }.width('100%').padding(14)
      if (this.message) Text(this.message).fontSize(13).fontColor('#A03623').margin({ left: 16, right: 16 })
      if (this.error()) Text(this.error()).fontSize(13).fontColor('#A03623').margin({ left: 16, right: 16 })
      Scroll() {
        Column({ space: 10 }) {
          if (this.settingsOpen && this.feature === 'notifications') {
            Text('Notification preferences').fontSize(18).fontWeight(FontWeight.Bold)
            Row() { Text('Comments').layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: this.notifications.settings().comments }).onChange((value: boolean) => { void this.setSetting('comments', value); }) }
            Row() { Text('Follows').layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: this.notifications.settings().follows }).onChange((value: boolean) => { void this.setSetting('follows', value); }) }
            Row() { Text('Likes').layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: this.notifications.settings().likes }).onChange((value: boolean) => { void this.setSetting('likes', value); }) }
            Row() { Text('Blogging prompts').layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: this.notifications.settings().prompts }).onChange((value: boolean) => { void this.setSetting('prompts', value); }) }
            Text('Blogging reminder').fontSize(18).fontWeight(FontWeight.Bold)
            TextInput({ text: this.reminderDay, placeholder: 'Day of week' }).onChange((value: string) => { this.reminderDay = value; })
            TextInput({ text: this.reminderHour, placeholder: 'Hour (0–23)' }).onChange((value: string) => { this.reminderHour = value; })
            Button('Add reminder').onClick(() => { void this.saveReminder(); })
            if (this.permissionDenied) Button('Open notification settings').onClick(() => { void this.openNotificationSettings(); })
            ForEach(this.notifications.settings().reminders, (item: FullReminder) => {
              Row({ space: 8 }) {
                Text(item.day + ' at ' + item.hour + ':00' + (item.deviceId === undefined ? ' · schedule unavailable' : '')).fontColor('#4F6170').layoutWeight(1)
                Button('Disable').onClick(() => { void this.disableReminder(item); })
              }
            })
          } else if (this.selected) {
            Text(this.selected.title || this.selected.author).fontSize(20).fontWeight(FontWeight.Bold)
            Text(this.selected.body).fontSize(15).fontColor('#394955')
            if (this.selected.articleId) Text('Post ' + this.selected.articleId).fontSize(12).fontColor('#687781')
            if (this.selected.date) Text(new Date(this.selected.date).toLocaleString()).fontSize(12).fontColor('#687781')
            if (this.selected.parentId) Text('In reply to ' + this.selected.parentId).fontSize(12).fontColor('#687781')
            if (this.feature === 'comments') {
              if (this.selected.parentId) {
                Text('Parent: ' + this.parentBody(this.selected.parentId)).fontSize(12).fontColor('#687781')
              }
              if (this.comments.can('moderate')) {
                Row({ space: 8 }) {
                  Button('Approve').onClick(() => { void this.moderate('approved'); })
                  Button('Pending').onClick(() => { void this.moderate('pending'); })
                  Button('Spam').onClick(() => { void this.moderate('spam'); })
                }
                if (this.selected.status === 'spam' || this.selected.status === 'trash') Button('Restore').onClick(() => { void this.moderate('restore'); })
              }
              Row({ space: 8 }) {
                if (this.comments.can('moderate')) Button('Trash').onClick(() => { void this.moderate('trash'); })
                if (this.comments.can('like')) Button((this.selected.liked ? 'Unlike' : 'Like') + ' · ' + (this.selected.likeCount || 0)).onClick(() => { if (this.selected) void this.comments.like(this.selected); })
                if (this.comments.can('delete')) Button('Delete').backgroundColor('#A5362A').onClick(() => AlertDialog.show({ message: 'Remove the selected comments from this site?', title: 'Delete comment?', primaryButton: { value: 'Cancel', action: (): void => {} }, secondaryButton: { value: 'Delete', action: (): void => { void this.moderate('delete'); } } }))
              }
              Row({ space: 8 }) {
                if (this.comments.can('reply')) Button('Reply').onClick(() => { this.setEditMode('reply'); })
                if (this.comments.can('edit')) Button('Edit').onClick(() => { this.setEditMode('edit'); })
              }
              if ((this.editMode === 'edit' && this.comments.can('edit')) || (this.editMode === 'reply' && this.comments.can('reply'))) TextInput({ text: this.draft, placeholder: this.editMode === 'edit' ? 'Edit comment' : 'Reply to comment' }).onChange((value: string) => { this.draft = value; this.persistDraft(); })
              if (this.editMode === 'edit' && this.comments.can('edit')) {
                TextInput({ text: this.draftAuthor, placeholder: 'Author' }).onChange((value: string) => { this.draftAuthor = value; this.persistDraft(); })
                TextInput({ text: this.draftEmail, placeholder: 'Email' }).onChange((value: string) => { this.draftEmail = value; this.persistDraft(); })
                TextInput({ text: this.draftUrl, placeholder: 'Website URL' }).onChange((value: string) => { this.draftUrl = value; this.persistDraft(); })
                Button('Save edit').onClick(() => { void this.submitEdit(); })
              } else if (this.comments.can('reply')) Button('Send reply').onClick(() => { void this.submitReply(); })
            } else {
              Row({ space: 8 }) {
                if (this.notifications.can('read')) Button(this.selected.read ? 'Mark unread' : 'Mark read').onClick(() => { if (this.selected) void this.notifications.mark(this.selected, !this.selected.read); })
                if (this.notifications.can('like')) Button(this.selected.liked ? 'Unlike' : 'Like').onClick(() => { if (this.selected) void this.likeNotification(); })
              }
              if (this.selected.status === 'prompt' && this.notifications.can('prompt') && this.selected.title.trim() &&
                this.notifications.state().load.phase !== 'error' && this.notifications.state().load.phase !== 'unavailable') {
                TextInput({ text: this.draft, placeholder: 'Your answer' }).onChange((value: string) => { this.draft = value; })
                Button('Create post draft').onClick(() => { void this.answer(); })
              }
              if (this.selected.status === 'prompt' && (!this.notifications.can('prompt') || !this.selected.title.trim() ||
                this.notifications.state().load.phase === 'error' || this.notifications.state().load.phase === 'unavailable')) {
                Text('This prompt is unavailable').fontSize(13).fontColor('#A03623')
                Button('Retry prompt').onClick(() => { void this.notifications.retry(); })
              }
              if (this.selected.status === 'comments' && this.selected.parentId) {
                TextInput({ text: this.draft, placeholder: 'Reply to comment' }).onChange((value: string) => { this.draft = value; })
                Row({ space: 8 }) {
                  if (this.comments.can('reply')) Button('Reply').onClick(() => { void this.replyToNotification(); })
                  if (this.comments.can('moderate')) Button('Approve').onClick(() => { void this.moderateNotice('approved'); })
                  if (this.comments.can('moderate')) Button('Spam').onClick(() => { void this.moderateNotice('spam'); })
                }
              }
              if (this.selected.status === 'likes') {
                Text('People who liked this · ' + (this.selected.likeCount || this.selected.likedUsers?.length || 0)).fontSize(13).fontColor('#687781')
                ForEach(this.likerUsers, (user: FullLiker) => {
                  Button(user.name).onClick(() => { this.likerProfile = user.id; })
                }, (user: FullLiker) => user.id)
                if (this.likerHasMore) Button('More likers').onClick(() => { void this.loadLikers(this.likerPage + 1); })
                if (this.likerError) { Text(this.likerError).fontSize(13).fontColor('#A03623'); Button('Retry likers').onClick(() => { void this.loadLikers(this.likerPage); }) }
                if (this.likerProfile) {
                  Text('Profile').fontSize(18).fontWeight(FontWeight.Bold)
                  ForEach(this.likerUsers.filter((user: FullLiker) => user.id === this.likerProfile), (user: FullLiker) => {
                    Text(user.name).fontSize(15)
                    if (user.bio) Text(user.bio).fontSize(13)
                    if (user.url) Text(user.url).fontSize(12).fontColor('#006AA6')
                  }, (user: FullLiker) => user.id)
                  Button('Back to likers').onClick(() => { this.likerProfile = ''; })
                }
              }
            }
          } else {
            if (this.feature === 'comments') {
              Text('Add a local comment for moderation').fontSize(14).fontColor('#4F6170')
              TextInput({ text: this.newAuthor, placeholder: 'Commenter name' }).onChange((value: string) => { this.newAuthor = value; })
              TextInput({ text: this.newArticleId, placeholder: 'Post ID (optional)' }).onChange((value: string) => { this.newArticleId = value; })
              TextInput({ text: this.newBody, placeholder: 'Comment' }).onChange((value: string) => { this.newBody = value; })
              if (this.comments.can('reply')) Button('Add comment').onClick(() => { void this.comments.create(this.newAuthor, this.newBody, this.newArticleId).then((saved: boolean) => { this.message = saved ? 'Local comment added' : 'Enter a name and comment'; if (saved) { const item = this.comments.items()[0]; if (item) void this.notifications.addCommentNotice(item.id, item.author, item.body); this.newBody = ''; } }); })
            } else {
              Text('Add a local blogging prompt').fontSize(14).fontColor('#4F6170')
              TextInput({ text: this.newBody, placeholder: 'Prompt question' }).onChange((value: string) => { this.newBody = value; })
              if (this.notifications.can('prompt')) Button('Add prompt').onClick(() => { void this.notifications.addPrompt(this.newBody).then((saved: boolean) => { this.message = saved ? 'Local prompt added' : 'Enter a question'; if (saved) this.newBody = ''; }); })
            }
            TextInput({ text: this.search, placeholder: 'Search' }).onChange((value: string) => this.searchFor(value))
            Scroll() {
              Row({ space: 7 }) {
                ForEach(this.feature === 'comments' ? ['all', 'pending', 'unreplied', 'approved', 'spam', 'trash'] : ['all', 'unread', 'comments', 'follows', 'likes', 'prompt'], (value: string) => {
                  Button(value).type(ButtonType.Normal).fontSize(12).backgroundColor(this.filter === value ? '#006AA6' : '#E8F2F8').fontColor(this.filter === value ? '#FFFFFF' : '#006AA6').onClick(() => this.chooseFilter(value))
                }, (value: string) => value)
              }
            }.scrollable(ScrollDirection.Horizontal).height(44)
            if (this.phase() === 'loading') Text('Loading…').fontColor('#687781')
            if (this.phase() === 'empty' || (this.phase() === 'ready' && this.rows().length === 0)) Text('Nothing here yet').fontColor('#687781')
            if (this.phase() === 'error' || this.phase() === 'unavailable') Button('Retry').onClick(() => { if (this.feature === 'comments') void this.comments.retry(); else void this.notifications.retry(); })
            ForEach(this.rows(), (item: FullContentItem) => {
              Row() {
                if (this.feature === 'comments') Button(this.comments.selected().includes(item.id) ? '✓' : '○').type(ButtonType.Normal).onClick(() => this.comments.toggle(item.id))
                Column({ space: 4 }) {
                  Text(item.title || item.author || 'Notification').fontSize(16).fontWeight(FontWeight.Medium)
                  Text(item.body).fontSize(13).maxLines(2).fontColor('#687781')
                  Text(item.status + (item.read ? ' · Read' : '')).fontSize(11).fontColor('#006AA6')
                }.layoutWeight(1).onClick(() => { if (this.feature === 'comments') this.openComment(item); else this.openNotification(item); })
              }.padding(12).backgroundColor('#FFFFFF').borderRadius(10).width('100%')
            }, (item: FullContentItem) => item.id)
            if (this.feature === 'comments') {
              if (this.comments.selected().length > 0 && this.comments.can('moderate')) Row({ space: 8 }) {
                Button('Approve selected').onClick(() => { void this.moderate('approved'); })
                Button('Pending selected').onClick(() => { void this.moderate('pending'); })
                Button('Spam selected').onClick(() => { void this.moderate('spam'); })
                Button('Trash selected').onClick(() => { void this.moderate('trash'); })
              }
              if (this.comments.selected().length > 0 && this.comments.can('delete')) Button('Delete selected').backgroundColor('#A5362A').onClick(() => AlertDialog.show({ message: 'Remove the selected comments from this site?', title: 'Delete selected comments?', primaryButton: { value: 'Cancel', action: (): void => {} }, secondaryButton: { value: 'Delete', action: (): void => { void this.moderate('delete'); } } }))
              if (this.comments.canUndo() && this.comments.can('moderate')) Button('Undo last moderation').onClick(() => { void this.comments.undo(); })
            }
            Row({ space: 8 }) {
              Button('Previous').onClick(() => { if (this.feature === 'comments') this.comments.previousPage(); else this.notifications.previousPage(); })
              Button('Next').enabled(this.feature === 'comments' ? this.comments.hasMore() : this.notifications.hasMore())
                .onClick(() => { if (this.feature === 'comments') this.comments.nextPage(); else this.notifications.nextPage(); })
            }
          }
        }.padding(16).width('100%')
      }.layoutWeight(1)
    }.width('100%').height('100%').backgroundColor('#F6F8FA')
  }
}

import { FullPostsPort, FullTaxonomyTerm } from '../core/FullPosts';
import { FullMediaPort } from '../core/FullMedia';
import { FullContentItem, emptyContentItem } from '../core/FullContentPort';
import { Runtime } from '../app/Runtime';
import { BlockEditor } from '../platform/BlockEditor';
import common from '@ohos.app.ability.common';
import { pickMediaFiles, pickPhotosAndVideos } from '../platform/MediaPicker';
import { UploadFile } from '../core/UploadQueue';
import { FullWorkItem } from '../core/FullWorkQueue';
import { FullMediaChoicePicker, FullTermPicker } from '../components/FullPicker';
import { FullImageTransformPreview } from '../components/FullEditor';
import { transformFullImage, FullTransformedImage } from '../platform/FullImageTransform';
import { FullMediaBytes, FullStoredMedia } from '../platform/FullMediaBytes';
import { FullScope } from '../core/FullContract';

function escapeFullHtml(value: string): string {
  return value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
}

@Component
export struct FullEditorialPanel {
  posts!: FullPostsPort;
  media!: FullMediaPort;
  @Prop feature: string = 'posts';
  @Prop initialPostId: string = '';
  onBack: () => void = (): void => {};
  @State private revision: number = 0;
  @State private selected: FullContentItem | null = null;
  @State private title: string = '';
  @State private body: string = '';
  @State private excerpt: string = '';
  @State private slug: string = '';
  @State private tags: string = '';
  @State private image: string = '';
  @State private categoryIds: string[] = [];
  @State private tagIds: string[] = [];
  @State private termsOpen: string = '';
  @State private settingsOpen: boolean = false;
  @State private settingsExcerpt: string = '';
  @State private settingsSlug: string = '';
  @State private editorMode: string = 'blocks';
  @State private previewOpen: boolean = false;
  @State private bodyPickerOpen: boolean = false;
  @State private editorVersion: number = 0;
  @State private revisionPreviewIndex: number = -1;
  @State private showDrafts: boolean = false;
  @State private author: string = '';
  @State private schedule: string = '';
  @State private search: string = '';
  @State private filter: string = 'all';
  @State private message: string = '';
  @State private showPicker: boolean = false;
  @State private crop: string = '';
  @State private rotation: number = 0;
  @State private scopeToken: string = '';
  @State private initialOpenedToken: string = '';
  private autosaveTimer: number = -1;
  private mediaSequence: number = 0;
  private changed(): void {
    const token = this.feature + ':' + (this.feature === 'posts' ? this.posts.scopeToken() : this.media.scopeToken());
    if (token !== this.scopeToken) {
      if (this.autosaveTimer >= 0) { clearTimeout(this.autosaveTimer); this.autosaveTimer = -1; }
      this.scopeToken = token; this.selected = null; this.title = ''; this.body = ''; this.excerpt = '';
      this.slug = ''; this.tags = ''; this.image = ''; this.author = ''; this.schedule = '';
      this.categoryIds = []; this.tagIds = []; this.termsOpen = ''; this.previewOpen = false; this.bodyPickerOpen = false;
      this.settingsOpen = false; this.settingsExcerpt = ''; this.settingsSlug = '';
      this.revisionPreviewIndex = -1;
      this.showDrafts = false;
      this.search = ''; this.filter = 'all'; this.message = ''; this.showPicker = false;
      this.initialOpenedToken = '';
    }
    this.openInitialPost();
    this.revision++;
  }
  private openInitialPost(): void {
    if (this.feature !== 'posts' || !this.initialPostId) return;
    const token = this.posts.scopeToken() + '/' + this.initialPostId;
    if (this.initialOpenedToken === token) return;
    const item = this.posts.items().find((post: FullContentItem) => post.id === this.initialPostId);
    if (item) { this.initialOpenedToken = token; this.open(item); }
  }
  aboutToAppear(): void { this.scopeToken = this.feature + ':' + (this.feature === 'posts' ? this.posts.scopeToken() : this.media.scopeToken()); this.posts.onChanged = () => this.changed(); this.media.onChanged = () => this.changed(); this.posts.queue.onChanged = () => this.changed(); this.media.queue.onChanged = () => this.changed(); if (this.feature === 'posts') this.posts.startActiveSchedule(); this.openInitialPost(); }
  aboutToDisappear(): void { if (this.feature === 'posts') this.posts.stopActiveSchedule(); if (this.autosaveTimer >= 0) { clearTimeout(this.autosaveTimer); this.autosaveTimer = -1; if (this.feature === 'posts' && this.selected) void this.posts.autosaveLocal(this.draft()); } this.posts.onChanged = null; this.media.onChanged = null; this.posts.queue.onChanged = null; this.media.queue.onChanged = null; }
  private activeRows(): FullContentItem[] { return this.feature === 'posts' ? this.posts.visible() : this.media.visible(); }
  private phase(): string { return this.feature === 'posts' ? this.posts.state().load.phase : this.media.state().load.phase; }
  private busy(): boolean { return this.feature === 'posts' ? this.posts.state().busy : this.media.state().busy; }
  private error(): string { return this.feature === 'posts' ? this.posts.state().error || '' : this.media.state().error || ''; }
  private open(item: FullContentItem): void {
    this.showDrafts = false;
    this.selected = item; this.title = item.title; this.body = item.body; this.excerpt = item.excerpt;
    this.slug = item.slug; this.tags = item.tags; this.image = item.image; this.author = item.author;
    this.categoryIds = item.categoryIds ? item.categoryIds.slice() : [];
    this.tagIds = item.tagIds ? item.tagIds.slice() : [];
    this.previewOpen = false; this.termsOpen = ''; this.bodyPickerOpen = false;
    this.settingsOpen = false; this.settingsExcerpt = item.excerpt; this.settingsSlug = item.slug;
    this.revisionPreviewIndex = -1;
    this.schedule = item.status === 'scheduled' ? new Date(item.date).toISOString().slice(0, 16) : '';
    this.crop = ''; this.rotation = 0;
    this.message = '';
  }
  private draft(): FullContentItem {
    const item = this.selected ? JSON.parse(JSON.stringify(this.selected)) as FullContentItem : this.posts.newDraft();
    item.title = this.title; item.body = this.body; item.excerpt = this.excerpt; item.slug = this.slug;
    item.tags = this.tags; item.image = this.image; item.author = this.author;
    item.categoryIds = this.categoryIds.slice(); item.tagIds = this.tagIds.slice();
    if (this.schedule) item.date = Date.parse(this.schedule);
    return item;
  }
  private capture(): void {
    if (this.feature !== 'posts') return;
    if (this.autosaveTimer >= 0) clearTimeout(this.autosaveTimer);
    const item = this.draft();
    const scope = this.posts.scopeToken();
    this.autosaveTimer = setTimeout(() => {
      this.autosaveTimer = -1;
      if (this.posts.scopeToken() !== scope) return;
      void this.posts.autosaveLocal(item).then((saved: boolean) => {
        if (!saved && this.posts.scopeToken() === scope) this.message = 'Local draft was not saved';
      });
    }, 450);
  }
  private async deleteMedia(): Promise<void> {
    const scope = this.media.scope();
    if (!scope) return;
    const selected = this.media.items().filter((row: FullContentItem) => this.media.selected().includes(row.id));
    if (!await this.media.deleteSelected()) return;
    const storage = new FullMediaBytes(getContext(this) as common.UIAbilityContext);
    for (const item of selected) {
      if (!item.localPath || this.media.items().some((row: FullContentItem) => row.localPath === item.localPath)) continue;
      try { storage.remove(scope, item.localPath); }
      catch (error) { this.message = 'Media removed. A private file could not be cleared.'; }
    }
  }
  private async savePost(status: string): Promise<void> {
    if (!this.selected) return;
    const draft = this.draft();
    if (!draft.title.trim() && !draft.body.trim()) { this.message = 'Add a title or content'; return; }
    if (status === 'scheduled' && (!this.schedule || !Number.isFinite(draft.date) || draft.date <= Date.now() + 60000)) { this.message = 'Choose a future date and time'; return; }
    for (let index = 0; index < draft.slug.length; index++) {
      const char = draft.slug.charAt(index);
      if (!((char >= 'a' && char <= 'z') || (char >= '0' && char <= '9') || char === '-')) {
        this.message = 'Slug accepts lowercase letters, numbers and hyphens'; return;
      }
    }
    const saved = await this.posts.save(draft, status);
    if (saved) { this.message = status === 'draft' ? 'Draft saved' : status === 'scheduled' ? (this.posts.remote() ? 'Schedule confirmed by service' : 'Scheduled on this controlled local site') : (this.posts.remote() ? 'Publication confirmed by service' : 'Published on this controlled local site'); this.selected = null; }
    else this.message = this.posts.state().error || 'Could not save post; your edits remain here';
  }
  private async queuePost(): Promise<void> {
    if (!this.selected) return;
    const post = this.draft();
    const status = this.schedule ? 'scheduled' : 'published';
    const queued = await this.posts.queueOffline(post, status);
    this.message = queued ? 'Post queued for retry on this site' : 'Could not queue post; check the date and permissions';
  }
  private confirmPost(status: string): void {
    AlertDialog.show({ title: status === 'scheduled' ? 'Schedule this post?' : 'Publish this post?',
      message: status === 'scheduled' ? this.schedule : 'Publish the current title and content now?',
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Confirm', action: (): void => { void this.savePost(status); } } });
  }
  private confirmSettings(): void {
    this.excerpt = this.settingsExcerpt;
    this.slug = this.settingsSlug.trim();
    this.settingsOpen = false;
    this.capture();
  }
  private revisionPreview(): FullContentItem | null {
    if (!this.selected || !this.selected.revisions || this.revisionPreviewIndex < 0 ||
      this.revisionPreviewIndex >= this.selected.revisions.length) return null;
    return JSON.parse(this.selected.revisions[this.revisionPreviewIndex]) as FullContentItem;
  }
  private revisionPreviewLabel(): string { const item = this.revisionPreview(); return item ? new Date(item.savedAt || item.date).toLocaleString() : ''; }
  private revisionPreviewTitle(): string { const item = this.revisionPreview(); return item ? item.title : ''; }
  private revisionPreviewBody(): string { const item = this.revisionPreview(); return item ? item.body : ''; }
  private applyRevision(): void {
    const previous = this.revisionPreview();
    if (!previous) return;
    this.title = previous.title; this.body = previous.body; this.excerpt = previous.excerpt;
    this.slug = previous.slug; this.tags = previous.tags; this.image = previous.image;
    this.author = previous.author; this.categoryIds = previous.categoryIds || []; this.tagIds = previous.tagIds || [];
    this.revisionPreviewIndex = -1; this.editorVersion++; this.capture();
  }
  private async saveMedia(): Promise<void> {
    if (!this.selected) return;
    const saved = await this.media.edit(this.selected, this.title, this.excerpt, this.slug, this.body);
    if (saved) this.selected = null; else this.message = this.media.state().error || 'Could not save media';
  }
  private async upload(photos: boolean): Promise<void> {
    try {
      if (!this.media.can('upload')) { this.message = 'Upload permission is unavailable'; return; }
      const scope: FullScope | null = this.media.scope();
      if (!scope) { this.message = 'Select a site first'; return; }
      const context = getContext(this) as common.UIAbilityContext;
      const files: UploadFile[] = photos ? await pickPhotosAndVideos() : await pickMediaFiles(context);
      if (!files.length) { this.message = 'Selection cancelled'; return; }
      if (scope !== this.media.scope()) { this.message = 'The selected site changed'; return; }
      const storage = new FullMediaBytes(context);
      let imported = 0;
      for (const file of files) {
        const stored: FullStoredMedia = storage.write(scope, file);
        const item = emptyContentItem(); item.id = 'local-' + Date.now() + '-' + (++this.mediaSequence);
        item.title = file.name; item.status = file.mime; item.image = stored.source;
        item.localPath = stored.path; item.detail = 'Import pending';
        item.accountId = scope.accountId; item.siteId = scope.siteId; item.localId = scope.localId;
        if (!await this.media.put(item)) throw new Error(this.media.state().error || 'Could not save selected media');
        if (!await this.media.queue.enqueue(item.id, 'upload')) throw new Error('Could not queue selected media');
        imported++;
        const job = this.media.queue.items().find((entry: FullWorkItem) => entry.entityId === item.id && entry.status === 'queued');
        if (job) await this.retryMediaJob(job.id);
      }
      this.message = imported + ' selected file(s) imported or queued';
    } catch (error) { this.message = (error as Error).message; }
  }
  private async retryMediaJob(id: string): Promise<void> {
    const job = this.media.queue.items().find((entry: FullWorkItem) => entry.id === id);
    if (!job) return;
    const item = this.media.items().find((entry: FullContentItem) => entry.id === job.entityId);
    if (!item || !item.localPath) { this.message = 'Original file is unavailable'; return; }
    try {
      const scope = this.media.scope();
      if (!scope) throw new Error('The selected site changed');
      const storage = new FullMediaBytes(getContext(this) as common.UIAbilityContext);
      const encoded = storage.encoded(scope, item.localPath);
      if (encoded.length > 3500000 && this.media.remote()) throw new Error('This file exceeds the gateway upload limit');
      const saved = await this.media.retryJob(id, { name: item.title, mime: item.status, base64: encoded });
      if (saved) {
        const resolved = this.media.items().find((entry: FullContentItem) => entry.id === item.id);
        if (resolved && resolved.image.startsWith('https://')) {
          await this.posts.attachMediaResult(item.id, resolved.image);
          if (this.selected && this.selected.body.includes('Media pending upload')) {
            this.body = this.body.replace('<p data-media-id="' + item.id + '">Media pending upload</p>',
              '<figure data-media-id="' + item.id + '"><img src="' + resolved.image + '"></figure>');
          }
        }
      }
      if (!saved) this.message = this.media.state().error || 'Import failed; retry is available';
    } catch (error) { this.message = (error as Error).message; void this.media.queue.update(id, 'failed', 0, this.message); }
  }
  private async applyImageEdit(): Promise<void> {
    const selected = this.selected;
    if (!selected) return;
    try {
      const scope = this.media.scope();
      if (!scope) throw new Error('Select a site');
      const storage = new FullMediaBytes(getContext(this) as common.UIAbilityContext);
      const outputPath = storage.revisionPath(scope);
      const result: FullTransformedImage = await transformFullImage(selected.image, this.rotation, this.crop, storage, outputPath);
      const saved = await this.media.transform(selected, this.rotation, this.crop,
        result.source, result.mime, result.width, result.height);
      this.message = saved ? 'Edited image saved' : this.media.state().error || 'Could not save image edit';
      if (saved) this.selected = null;
    } catch (error) { this.message = (error as Error).message; }
  }
  private async insertBodyMedia(items: FullContentItem[]): Promise<void> {
    try {
      if (Runtime.flushEditor) await Runtime.flushEditor();
      let body = this.body;
      for (const item of items) {
        const marker = 'data-media-id="' + escapeFullHtml(item.id) + '"';
        if (body.includes(marker)) continue;
        const url = item.image || '';
        if (item.status.startsWith('image') && (url.startsWith('https://') || url.startsWith('data:'))) {
          body += '<figure ' + marker + '><img src="' + escapeFullHtml(url) + '" alt="' + escapeFullHtml(item.excerpt) + '"></figure>';
        } else body += '<p ' + marker + '>Media pending upload</p>';
      }
      this.body = body; this.bodyPickerOpen = false; this.editorVersion++; this.capture();
    } catch (error) { this.message = (error as Error).message; }
  }
  private chooseFilter(value: string): void { this.filter = value; if (this.feature === 'posts') this.posts.setFilter(value); else this.media.setFilter(value); }
  private searchFor(value: string): void { this.search = value; if (this.feature === 'posts') this.posts.setSearch(value); else this.media.setSearch(value); }

  build() {
    Column() {
      Row() {
        Button('‹ Back').type(ButtonType.Normal).backgroundColor('#E8F2F8').fontColor('#006AA6').onClick(() => { if (this.selected) this.selected = null; else this.onBack(); })
        Text(this.feature === 'posts' ? 'Posts' : 'Media library').fontSize(23).fontWeight(FontWeight.Bold).fontColor('#1D2327').margin({ left: 12 }).layoutWeight(1)
        if (this.feature === 'posts') Button('New').onClick(() => this.open(this.posts.newDraft()))
        else Button('Upload').onClick(() => this.upload(true))
      }.width('100%').padding(14)
      if (this.message) Text(this.message).fontSize(13).fontColor('#A03623').margin({ left: 16, right: 16, bottom: 8 })
      if (this.error()) Text(this.error()).fontSize(13).fontColor('#A03623').margin({ left: 16, right: 16 })
      if (this.selected) {
        Scroll() {
          Column({ space: 12 }) {
            TextInput({ text: this.title, placeholder: 'Title' }).onChange((value: string) => { this.title = value; this.capture(); })
            if (this.feature === 'posts') {
              Text('Autosave: ' + this.posts.autosavePhase()).fontSize(12).fontColor(this.posts.autosavePhase() === 'error' ? '#A03623' : '#687781')
              Row({ space: 8 }) {
                Button('Blocks').backgroundColor(this.editorMode === 'blocks' ? '#006AA6' : '#E8F2F8').onClick(() => { this.editorMode = 'blocks'; })
                Button('HTML').backgroundColor(this.editorMode === 'html' ? '#006AA6' : '#E8F2F8').onClick(() => { this.editorMode = 'html'; })
                Button(this.previewOpen ? 'Edit' : 'Preview').onClick(() => { this.previewOpen = !this.previewOpen; })
              }
              if (this.previewOpen) {
                Text(this.title || 'Untitled').fontSize(22).fontWeight(FontWeight.Bold)
                RichText(this.body || '<p>No content yet</p>').width('100%').backgroundColor('#FFFFFF').padding(12)
              } else if (this.editorMode === 'blocks') {
                BlockEditor({ content: this.body, onContent: (value: string): void => { this.body = value; this.capture(); }, onFailure: (value: string): void => { this.message = value; } }).id('full-post-editor-' + this.editorVersion).height(320)
              } else {
                TextArea({ text: this.body, placeholder: 'Write formatted HTML content' }).height(240).onChange((value: string) => { this.body = value; this.capture(); })
                Row({ space: 8 }) {
                  Button('Bold').onClick(() => { this.body += '<strong>bold text</strong>'; this.capture(); })
                  Button('Heading').onClick(() => { this.body += '<h2>Heading</h2>'; this.capture(); })
                  Button('Paragraph').onClick(() => { this.body += '<p>Paragraph</p>'; this.capture(); })
                }
              }
              Button('Insert media in body').onClick(() => { this.bodyPickerOpen = true; })
              if (this.bodyPickerOpen) FullMediaChoicePicker({ items: this.media.items(), multi: true,
                onConfirm: (items: FullContentItem[]): void => { void this.insertBodyMedia(items); },
                onCancel: (): void => { this.bodyPickerOpen = false; } })
              Button('Post settings').onClick(() => { this.settingsExcerpt = this.excerpt; this.settingsSlug = this.slug; this.settingsOpen = true; })
              if (this.settingsOpen) {
                TextInput({ text: this.settingsExcerpt, placeholder: 'Excerpt' }).onChange((value: string) => { this.settingsExcerpt = value; })
                TextInput({ text: this.settingsSlug, placeholder: 'Slug' }).onChange((value: string) => { this.settingsSlug = value; })
                Button('Categories (' + this.categoryIds.length + ')').onClick(() => { this.termsOpen = 'categories'; })
                Button('Tags (' + this.tagIds.length + ')').onClick(() => { this.termsOpen = 'tags'; })
                if (this.termsOpen === 'categories') FullTermPicker({ title: 'Site categories', terms: this.posts.categories(),
                  selectedIds: this.categoryIds, allowCreate: !this.posts.remote(),
                  onConfirm: (ids: string[]): void => { this.categoryIds = ids; this.termsOpen = ''; this.capture(); },
                  onCancel: (): void => { this.termsOpen = ''; } })
                if (this.termsOpen === 'tags') FullTermPicker({ title: 'Site tags', terms: this.posts.tagsCatalog(),
                  selectedIds: this.tagIds, allowCreate: !this.posts.remote(),
                  onConfirm: (ids: string[]): void => { this.tagIds = ids; this.termsOpen = ''; this.capture(); },
                  onCancel: (): void => { this.termsOpen = ''; } })
                Row({ space: 8 }) {
                  Button('Cancel settings').onClick(() => { this.settingsOpen = false; this.termsOpen = ''; })
                  Button('Confirm settings').onClick(() => this.confirmSettings())
                }
              }
              TextInput({ text: this.author, placeholder: 'Author' }).onChange((value: string) => { this.author = value; this.capture(); })
              TextInput({ text: this.image, placeholder: 'Featured image URL or media ID' }).onChange((value: string) => { this.image = value; this.capture(); })
              if (this.image.startsWith('https://') || this.image.startsWith('file://') || this.image.startsWith('data:')) Image(this.image).width('100%').height(180).objectFit(ImageFit.Contain)
              Button('Choose featured image').onClick(() => { this.showPicker = true; })
              if (this.image) Button('Remove featured image').onClick(() => { this.image = ''; this.capture(); })
              Button('Upload featured image').onClick(() => { void this.upload(true); })
              if (this.showPicker) {
                FullMediaChoicePicker({ items: this.media.items().filter((item: FullContentItem) => item.status.startsWith('image')),
                  onPick: (item: FullContentItem): void => { this.image = item.image || item.id; this.showPicker = false; this.capture(); },
                  onCancel: (): void => { this.showPicker = false; } })
              }
              TextInput({ text: this.schedule, placeholder: 'Schedule: YYYY-MM-DDTHH:mm' }).onChange((value: string) => { this.schedule = value; })
              Row({ space: 8 }) {
                Button('Save draft').enabled(this.posts.can('edit') && !this.busy()).onClick(() => { void this.savePost('draft'); })
                Button('Publish').enabled(this.posts.can('publish') && !this.busy()).onClick(() => this.confirmPost('published'))
                Button('Schedule').enabled(this.posts.can('schedule') && !this.busy()).onClick(() => this.confirmPost('scheduled'))
              }
              Button('Queue for later').enabled(this.posts.can('publish')).onClick(() => { void this.queuePost(); })
              if (this.selected.status !== 'trashed') Button('Trash').enabled(this.posts.can('trash')).backgroundColor('#A5362A').onClick(() => AlertDialog.show({ title: 'Move post to trash?', message: 'You can restore it from Trash.', primaryButton: { value: 'Cancel', action: (): void => {} }, secondaryButton: { value: 'Trash', action: (): void => { if (this.selected) void this.posts.trash(this.selected).then((saved: boolean) => { if (saved) this.selected = null; }); } } }))
              else Row({ space: 8 }) {
                Button('Restore').enabled(this.posts.can('restore')).onClick(() => { if (this.selected) void this.posts.restore(this.selected).then((saved: boolean) => { if (saved) this.selected = null; }); })
                Button('Delete forever').enabled(this.posts.can('delete')).backgroundColor('#A5362A').onClick(() => AlertDialog.show({ title: 'Delete post permanently?', message: 'This cannot be undone.', primaryButton: { value: 'Cancel', action: (): void => {} }, secondaryButton: { value: 'Delete', action: (): void => { if (this.selected) void this.posts.permanentDelete(this.selected).then((saved: boolean) => { if (saved) this.selected = null; }); } } }))
              }
              Text('Revision ' + this.selected.revision).fontSize(12).fontColor('#687781')
              if (this.selected.revisions && this.selected.revisions.length > 0) {
                Text('Revision history').fontSize(16).fontWeight(FontWeight.Bold)
                ForEach(this.selected.revisions, (value: string, index: number) => {
                  Button('View revision ' + (index + 1)).onClick(() => { this.revisionPreviewIndex = index; })
                })
                if (this.revisionPreview()) {
                  Text('Saved ' + this.revisionPreviewLabel()).fontSize(12).fontColor('#687781')
                  Text(this.revisionPreviewTitle()).fontSize(18).fontWeight(FontWeight.Bold)
                  RichText(this.revisionPreviewBody()).width('100%').backgroundColor('#FFFFFF')
                  Row({ space: 8 }) {
                    Button('Cancel restore').onClick(() => { this.revisionPreviewIndex = -1; })
                    Button('Use this revision').onClick(() => AlertDialog.show({ title: 'Restore this revision into the editor?', message: 'This will replace your current edits.', primaryButton: { value: 'Cancel', action: (): void => {} }, secondaryButton: { value: 'Restore', action: (): void => this.applyRevision() } }))
                  }
                }
              }
            } else {
              TextInput({ text: this.excerpt, placeholder: 'Caption' }).onChange((value: string) => { this.excerpt = value; })
              TextInput({ text: this.slug, placeholder: 'Alt text' }).onChange((value: string) => { this.slug = value; })
              TextInput({ text: this.body, placeholder: 'Description' }).onChange((value: string) => { this.body = value; })
              Button('Save metadata').onClick(() => { void this.saveMedia(); })
              if (this.selected.status.startsWith('image')) {
                FullImageTransformPreview({ source: this.selected.image, rotation: this.rotation, crop: this.crop })
                Row({ space: 8 }) {
                  Button('Rotate left').onClick(() => { this.rotation = (this.rotation + 270) % 360; })
                  Button('Rotate right').onClick(() => { this.rotation = (this.rotation + 90) % 360; })
                }
                Row({ space: 8 }) {
                  Button('Square crop').onClick(() => { this.crop = 'square'; })
                  Button('Wide crop').onClick(() => { this.crop = 'wide'; })
                  Button('Original').onClick(() => { this.crop = ''; this.rotation = 0; })
                }
                Button('Apply image edit').onClick(() => { void this.applyImageEdit(); })
              }
            }
          }.padding(16).width('100%')
        }.layoutWeight(1)
      } else {
        Scroll() {
          Column({ space: 10 }) {
            TextInput({ text: this.search, placeholder: 'Search' }).onChange((value: string) => this.searchFor(value))
            Scroll() {
              Row({ space: 7 }) {
                ForEach(this.feature === 'posts' ? ['all', 'published', 'draft', 'scheduled', 'trashed'] : ['all', 'image', 'document', 'video', 'audio'], (value: string) => {
                  Button(value).type(ButtonType.Normal).fontSize(12).backgroundColor(this.filter === value ? '#006AA6' : '#E8F2F8').fontColor(this.filter === value ? '#FFFFFF' : '#006AA6').onClick(() => this.chooseFilter(value))
                }, (value: string) => value)
              }
            }.scrollable(ScrollDirection.Horizontal).height(44)
            if (this.feature === 'posts' && this.posts.authors().length > 1) Scroll() {
              Row({ space: 7 }) {
                Button('All authors').onClick(() => { this.author = ''; this.posts.setAuthor(''); })
                ForEach(this.posts.authors(), (name: string) => {
                  Button(name).onClick(() => { this.author = name; this.posts.setAuthor(name); })
                }, (name: string) => name)
              }
            }.scrollable(ScrollDirection.Horizontal).height(42)
            if (this.phase() === 'loading') Text('Loading…').fontColor('#687781')
            if (this.phase() === 'empty' || (this.phase() === 'ready' && this.activeRows().length === 0)) Text('No items here yet').fontColor('#687781')
            if (this.phase() === 'error' || this.phase() === 'unavailable') Button('Retry').onClick(() => { if (this.feature === 'posts') void this.posts.retry(); else void this.media.retry(); })
            ForEach(this.activeRows(), (item: FullContentItem) => {
              Row() {
                if (this.feature === 'media') Button(this.media.selected().includes(item.id) ? '✓' : '○').type(ButtonType.Normal).onClick(() => this.media.toggle(item.id))
                if (this.feature === 'media') {
                  if (item.image) Image(item.image).width(48).height(48).objectFit(ImageFit.Cover).borderRadius(5)
                  else Text(item.status.startsWith('video') ? '▶' : item.status.startsWith('audio') ? '♫' : '▣').fontSize(25).fontColor('#006AA6').width(48)
                }
                Column({ space: 3 }) {
                  Text(item.title || 'Untitled').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#1D2327')
                  Text(item.status + ' · ' + (item.detail || item.author)).fontSize(12).fontColor('#687781')
                }.layoutWeight(1).onClick(() => this.open(item))
              }.padding(12).backgroundColor('#FFFFFF').borderRadius(10).width('100%')
            }, (item: FullContentItem) => item.id)
            Row({ space: 10 }) {
              Button('Previous').enabled(this.feature === 'posts' ? this.posts.page() > 0 : this.media.page() > 0).onClick(() => { if (this.feature === 'posts') this.posts.previousPage(); else this.media.previousPage(); })
              Button('Next').enabled(this.feature === 'posts' ? this.posts.hasMore() : this.media.hasMore())
                .onClick(() => { if (this.feature === 'posts') this.posts.nextPage(); else this.media.nextPage(); })
            }
            if (this.feature === 'posts') {
              Text(this.posts.remote() ? 'Connected workspace' : 'Local posts · publishing stays on this site').fontSize(12).fontColor('#687781')
              Button('Continue local draft').onClick(() => { void this.posts.restoreLocal().then((item: FullContentItem | null) => { if (item) this.open(item); else this.message = 'No local draft found'; }); })
              Button('Recover drafts (' + this.posts.drafts().length + ')').onClick(() => { this.showDrafts = !this.showDrafts; })
              if (this.showDrafts) {
                if (this.posts.drafts().length === 0) Text('No saved editor drafts on this site').fontSize(12).fontColor('#687781')
                ForEach(this.posts.drafts(), (draft: FullContentItem) => {
                  Button((draft.title || 'Untitled') + ' · ' + new Date(this.posts.draftSavedAt(draft.id)).toLocaleString())
                    .onClick(() => this.open(draft))
                }, (draft: FullContentItem) => draft.id)
              }
              Button('Undo last trash').onClick(() => { void this.posts.undo(); })
            }
            else {
              Button('Upload documents').onClick(() => this.upload(false))
              if (this.media.selected().length > 0) Button('Delete selected (' + this.media.selected().length + ')').backgroundColor('#A5362A').onClick(() => AlertDialog.show({ title: 'Delete selected media?', message: 'This cannot be undone.', primaryButton: { value: 'Cancel', action: (): void => {} }, secondaryButton: { value: 'Delete', action: (): void => { void this.deleteMedia(); } } }))
            }
            Text('Pending work').fontSize(16).fontWeight(FontWeight.Bold).margin({ top: 12 })
            ForEach(this.feature === 'posts' ? this.posts.queue.items() : this.media.queue.items(), (job: FullWorkItem) => {
              Row({ space: 8 }) {
                Column({ space: 3 }) {
                  Text(job.operation + ' · ' + job.status).fontSize(13)
                  Text(job.error || job.entityId).fontSize(11).fontColor('#687781')
                  Progress({ value: job.progress, total: 100 }).width(140)
                }.layoutWeight(1)
                Button('Retry').onClick(() => { if (this.feature === 'posts') void this.posts.retryJob(job.id); else void this.retryMediaJob(job.id); })
                Button('Cancel').onClick(() => { void (this.feature === 'posts' ? this.posts.queue.cancel(job.id) : this.media.queue.cancel(job.id)); })
              }.padding(9).backgroundColor('#FFFFFF').borderRadius(8)
            }, (job: FullWorkItem) => job.id)
          }.padding(16).width('100%')
        }.layoutWeight(1)
      }
    }.width('100%').height('100%').backgroundColor('#F6F8FA')
  }
}

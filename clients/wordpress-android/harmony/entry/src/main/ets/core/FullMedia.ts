import { FullController } from './FullController';
import { FullContentItem, FullContentPort, FullUploadPayload } from './FullContentPort';
import { FullScope } from './FullContract';
import { FullWorkQueue } from './FullWorkQueue';

export class FullMediaPort extends FullContentPort {
  private selectedIds: string[] = [];
  queue: FullWorkQueue;
  constructor(controller: FullController) { super(controller, 'media'); this.queue = new FullWorkQueue(controller, 'media-queue'); }
  open(scope: FullScope): void { this.selectedIds = []; super.open(scope); this.queue.open(scope); }
  can(action: string): boolean { return this.active() && this.controller.canAction('media', action); }
  remote(): boolean { return this.controller.isRemote(); }
  async retryJob(id: string, file: FullUploadPayload | null = null): Promise<boolean> {
    const job = this.queue.items().find((item) => item.id === id);
    if (!job || job.status === 'complete' || job.status === 'uploading' || !this.active() || !this.can('upload')) return false;
    const media = this.items().find((item: FullContentItem) => item.id === job.entityId);
    if (!media) { await this.queue.update(id, 'failed', 0, 'Media no longer exists'); return false; }
    if (!file || !file.base64 || !file.mime || !file.name) { await this.queue.update(id, 'failed', 0, 'Reselect the original file to complete import'); return false; }
    if (!await this.queue.update(id, 'uploading', 25, '')) return false;
    const next = JSON.parse(JSON.stringify(media)) as FullContentItem;
    next.detail = this.controller.isControlledLocal() ? 'Available in this controlled local site' : '';
    const saved = this.controller.isRemote() ?
      await this.replace(this.items().map((item: FullContentItem) => item.id === next.id ? next : item), 'upload', [next.id], file, job.id) :
      await this.put(next);
    if (!saved) { await this.queue.update(id, 'failed', 0, this.state().error || 'Import failed'); return false; }
    return this.queue.update(id, 'complete', 100, '');
  }
  selected(): string[] { return this.selectedIds; }
  toggle(id: string): void { this.selectedIds = this.selectedIds.includes(id) ? this.selectedIds.filter((value: string) => value !== id) : this.selectedIds.concat([id]); if (this.onChanged) this.onChanged(); }
  clearSelection(): void { this.selectedIds = []; if (this.onChanged) this.onChanged(); }
  async deleteSelected(): Promise<boolean> {
    if (!this.selectedIds.length || !this.can('delete')) return false;
    const remaining = this.items().filter((item: FullContentItem) => !this.selectedIds.includes(item.id));
    const saved = await this.replace(remaining, this.controller.isRemote() ? 'delete' : 'replace', this.selectedIds);
    if (saved) {
      this.selectedIds = this.failedIds();
      if (this.onChanged) this.onChanged();
    }
    return saved;
  }
  async edit(item: FullContentItem, title: string, caption: string, alt: string, description: string): Promise<boolean> {
    if (!this.can('edit')) return false;
    const next = JSON.parse(JSON.stringify(item)) as FullContentItem;
    next.title = title; next.detail = caption; next.excerpt = alt; next.body = description;
    next.revision++;
    return this.put(next);
  }
  async transform(item: FullContentItem, rotation: number, crop: string,
    source: string, mime: string, width: number, height: number): Promise<boolean> {
    if (!this.can('edit') || !item.status.startsWith('image') ||
      (!source.startsWith('data:image/') && !source.startsWith('file://')) ||
      !mime.startsWith('image/') || width < 1 || height < 1) return false;
    const next = JSON.parse(JSON.stringify(item)) as FullContentItem;
    next.tags = 'rotation=' + rotation + ';crop=' + crop;
    next.image = source; next.status = mime; next.width = width; next.height = height;
    if (source.startsWith('file://')) next.localPath = source.slice(7);
    next.revision++;
    return this.put(next);
  }
}
export function createMediaPort(controller: FullController): FullMediaPort { return new FullMediaPort(controller); }

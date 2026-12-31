@ObservedV2
export class PostRsSettingsPageViewModel {
  @Trace sticky: boolean = false;
  @Trace status: string = 'draft';
  @Trace slug: string = '';
  @Trace excerpt: string = '';
  @Trace password: string = '';
  @Trace dirty: boolean = false;
  @Trace loading: boolean = false;
  @Trace error: boolean = false;

  loadFromPost(sticky: boolean, status: string, slug: string, excerpt: string, password: string): void {
    this.sticky = sticky;
    this.status = status;
    this.slug = slug;
    this.excerpt = excerpt;
    this.password = password;
    this.dirty = false;
    this.error = false;
  }

  toggleSticky(): void {
    this.sticky = !this.sticky;
    this.dirty = true;
  }

  setStatus(value: string): void {
    this.status = value;
    this.dirty = true;
  }

  setSlug(value: string): void {
    this.slug = value.trim();
    this.dirty = true;
  }

  setExcerpt(value: string): void {
    this.excerpt = value;
    this.dirty = true;
  }

  setPassword(value: string): void {
    this.password = value;
    this.dirty = true;
  }
}
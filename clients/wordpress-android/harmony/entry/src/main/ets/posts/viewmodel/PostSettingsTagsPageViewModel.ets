@ObservedV2
export class PostSettingsTagsPageViewModel {
  @Trace tags: string = '';
  @Trace siteMissing: boolean = false;
  @Trace localSiteId: number = 0;

  configure(localSiteId: number | undefined, tags: string | undefined): void {
    if (localSiteId === undefined || localSiteId <= 0) {
      this.siteMissing = true;
      return;
    }
    this.siteMissing = false;
    this.localSiteId = localSiteId;
    this.tags = tags ?? '';
  }

  setTags(value: string): void {
    this.tags = value;
  }
}
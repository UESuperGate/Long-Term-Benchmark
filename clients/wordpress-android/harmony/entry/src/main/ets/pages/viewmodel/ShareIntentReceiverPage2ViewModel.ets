export interface ShareChooserSite {
  localId: number;
  name: string;
  domain: string;
  iconUrl: string;
}

@ObservedV2
export class ShareIntentReceiverPage2ViewModel {
  @Trace private chosenId: number = -1;

  select(id: number): void {
    this.chosenId = id;
  }

  selectedId(sites: ShareChooserSite[], lastUsedSiteId: number): number {
    if (sites.some((site: ShareChooserSite) => site.localId === this.chosenId)) {
      return this.chosenId;
    }
    if (sites.some((site: ShareChooserSite) => site.localId === lastUsedSiteId)) {
      return lastUsedSiteId;
    }
    return sites.length > 0 ? sites[0].localId : -1;
  }
}
import { SiteRecord } from '../../../persistence/model/SiteRecord';
import { decodeBasicHtmlEntities } from '../../../posts/repository/TaxonomyRepository';

/** Serializable site handle for settings hosts and auth error flows. */
export class SiteReference {
  localId: number;
  siteId: number;
  name: string;
  url: string;
  isWpCom: boolean;
  isUsingWpComRestApi: boolean;

  constructor(site: SiteRecord) {
    this.localId = site.localId;
    this.siteId = site.siteId;
    this.name = site.name;
    this.url = site.url;
    this.isWpCom = site.isWpCom;
    this.isUsingWpComRestApi = site.isUsingWpComRestApi;
  }

  static fromRecord(site: SiteRecord | undefined): SiteReference | undefined {
    if (site === undefined) {
      return undefined;
    }
    return new SiteReference(site);
  }

  displayTitle(): string {
    const raw = this.name.length > 0 ? this.name : this.url;
    return decodeBasicHtmlEntities(raw);
  }
}
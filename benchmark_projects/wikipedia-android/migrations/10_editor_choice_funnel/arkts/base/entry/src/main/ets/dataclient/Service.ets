/* Port of the authority helpers of dataclient/Service.kt (r/50600). */
import { WikiSite } from './WikiSite';

const BASE_AUTHORITY_WIKIMEDIA = 'wikimedia.org';
const BASE_AUTHORITY_WIKIDATA = 'wikidata.org';

export class Service {
  static isWikimediaAuthority(authority: string | null): boolean {
    if (authority === null || authority.length === 0) {
      return false;
    }
    return authority === WikiSite.BASE_DOMAIN || authority.endsWith(`.${WikiSite.BASE_DOMAIN}`) ||
      authority === BASE_AUTHORITY_WIKIMEDIA || authority.endsWith(`.${BASE_AUTHORITY_WIKIMEDIA}`) ||
      authority === BASE_AUTHORITY_WIKIDATA || authority.endsWith(`.${BASE_AUTHORITY_WIKIDATA}`);
  }
}

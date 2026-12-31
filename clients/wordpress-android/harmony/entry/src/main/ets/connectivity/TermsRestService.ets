import { SiteRecord } from '../persistence/model/SiteRecord';
import { WpApiRootResolver } from './WpApiRootResolver';
import { WpComAuthProvider } from './WpComAuthProvider';
import { WpHttpTransport } from './WpHttpTransport';
import {
  WpAuthenticationKind,
  WpBasicCredentials,
  WpHttpMethod,
  WpHttpRequestOptions,
  WpRequestAuth
} from './model/WpNetworkTypes';
import { wpSiteDirectRestClient } from './WpSiteDirectRestClient';

export interface RemoteTerm {
  id: number;
  name: string;
  slug: string;
  description: string;
  parent: number;
  count: number;
}

export interface TermWriteBody {
  name: string;
  slug: string;
  description: string;
  parent?: number | null;
}

export interface TermDeleteResponse {
  deleted: boolean;
}

export interface TermListResult {
  terms: RemoteTerm[];
  complete: boolean;
}

interface TermUpsertPayload {
  name: string;
  slug: string;
  description: string;
  parent?: number;
}

export class TermsRestService {
  private static collectionUrl(site: SiteRecord, taxonomySlug: string): string {
    if (site.isWpCom || site.isUsingWpComRestApi) {
      return `https://public-api.wordpress.com/wp/v2/sites/${site.siteId}/${taxonomySlug}`;
    }
    const root = WpApiRootResolver.resolveApiRootUrl(site);
    return `${root}/wp/v2/${taxonomySlug}`;
  }

  private static auth(site: SiteRecord): WpRequestAuth {
    if (site.isWpCom || site.isUsingWpComRestApi) {
      return WpComAuthProvider.resolveAuth();
    }
    const basic: WpBasicCredentials = {
      username: site.apiRestUsername,
      password: site.apiRestPassword
    };
  const auth: WpRequestAuth = { kind: WpAuthenticationKind.BASIC, basic };
    return auth;
  }

  private static async request(
    site: SiteRecord,
    method: WpHttpMethod,
    url: string,
    query?: Record<string, string>,
    body?: string | Object
  ) {
    const transport = WpHttpTransport.getShared();
    const options: WpHttpRequestOptions = {
      method,
      url,
      query,
      body,
      auth: TermsRestService.auth(site),
      maxRetries: method === WpHttpMethod.GET ? 3 : 0
    };
    return await transport.execute(options);
  }

  static async listAll(
    site: SiteRecord,
    taxonomySlug: string,
    search: string,
    orderBy?: string,
    order?: string
  ): Promise<TermListResult> {
    const base = TermsRestService.collectionUrl(site, taxonomySlug);
    const terms: RemoteTerm[] = [];
    let page = 1;
    let complete = true;
    while (true) {
      const query: Record<string, string> = {} as Record<string, string>;
      query.context = 'edit';
      query.per_page = '100';
      query.page = `${page}`;
      if (search.length > 0) {
        query.search = search;
      }
      if (orderBy !== undefined) {
        query.orderby = orderBy;
      }
      if (order !== undefined) {
        query.order = order;
      }
      const resp = await TermsRestService.request(site, WpHttpMethod.GET, base, query);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        complete = page === 1 ? false : complete;
        break;
      }
      const chunk = JSON.parse(resp.body) as RemoteTerm[];
      if (!Array.isArray(chunk) || chunk.length === 0) {
        break;
      }
      for (let i = 0; i < chunk.length; i++) {
        const row = chunk[i];
        const mapped: RemoteTerm = {
          id: row.id,
          name: row.name,
          slug: row.slug ?? '',
          description: row.description ?? '',
          parent: row.parent ?? 0,
          count: row.count ?? 0
        };
        terms.push(mapped);
      }
      if (chunk.length < 100) {
        break;
      }
      page++;
    }
    const result: TermListResult = { terms, complete };
    return result;
  }

  static async create(
    site: SiteRecord,
    taxonomySlug: string,
    body: TermWriteBody,
    hierarchical: boolean
  ): Promise<RemoteTerm | undefined> {
    const payload: TermUpsertPayload = {
      name: body.name,
      slug: body.slug,
      description: body.description
    };
    if (hierarchical) {
      payload.parent = body.parent ?? 0;
    }
    const url = TermsRestService.collectionUrl(site, taxonomySlug);
    const resp = await TermsRestService.request(site, WpHttpMethod.POST, url, undefined, JSON.stringify(payload));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return undefined;
    }
    return JSON.parse(resp.body) as RemoteTerm;
  }

  static async update(
    site: SiteRecord,
    taxonomySlug: string,
    termId: number,
    body: TermWriteBody
  ): Promise<RemoteTerm | undefined> {
    const payload: TermUpsertPayload = {
      name: body.name,
      slug: body.slug,
      description: body.description,
      parent: body.parent ?? 0
    };
    const url = `${TermsRestService.collectionUrl(site, taxonomySlug)}/${termId}`;
    if (site.isWpCom || site.isUsingWpComRestApi) {
      const resp = await TermsRestService.request(site, WpHttpMethod.POST, url, undefined, JSON.stringify(payload));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return undefined;
      }
      return JSON.parse(resp.body) as RemoteTerm;
    }
    const directResp = await wpSiteDirectRestClient.post(
      site,
      `/wp/v2/${taxonomySlug}/${termId}`,
      JSON.stringify(payload)
    );
    if (directResp.statusCode < 200 || directResp.statusCode >= 300) {
      return undefined;
    }
    return JSON.parse(directResp.body) as RemoteTerm;
  }

  static async delete(site: SiteRecord, taxonomySlug: string, termId: number): Promise<boolean> {
    if (site.isWpCom || site.isUsingWpComRestApi) {
      const url = `${TermsRestService.collectionUrl(site, taxonomySlug)}/${termId}`;
      const deleteQuery: Record<string, string> = {} as Record<string, string>;
      deleteQuery.force = 'true';
      const resp = await TermsRestService.request(site, WpHttpMethod.DELETE, url, deleteQuery);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return false;
      }
      const body = JSON.parse(resp.body) as TermDeleteResponse;
      return body.deleted === true;
    }
    const deleteQuery: Record<string, string> = {} as Record<string, string>;
    deleteQuery.force = 'true';
    const resp = await wpSiteDirectRestClient.delete(site, `/wp/v2/${taxonomySlug}/${termId}`, deleteQuery);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      return false;
    }
    const body = JSON.parse(resp.body) as TermDeleteResponse;
    return body.deleted === true;
  }
}
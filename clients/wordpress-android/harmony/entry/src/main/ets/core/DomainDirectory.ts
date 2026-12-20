import { HttpReply } from './WordPress';

export interface AccountDomain {
  domain: string;
  blogName: string;
  siteSlug: string;
  type: string;
  status: string;
  expiry: string;
}

interface DomainResponseRow {
  domain?: string | null;
  blog_name?: string | null;
  site_slug?: string | null;
  type?: string | null;
  domain_status?: { status?: string | null } | null;
  expiry?: string | null;
}

export function decodeAccountDomains(reply: HttpReply): AccountDomain[] {
  if (reply.status < 200 || reply.status >= 300) {
    throw new Error(`Could not load domains (HTTP ${reply.status}).`);
  }
  const response = JSON.parse(reply.body) as { domains?: DomainResponseRow[] | null } | null;
  if (!response || typeof response !== 'object' || Array.isArray(response) ||
    (response.domains != null && !Array.isArray(response.domains))) {
    throw new Error('The service returned an invalid domain list.');
  }
  return (response.domains ?? []).map((row: DomainResponseRow): AccountDomain => {
    if (!row || typeof row !== 'object' || Array.isArray(row)) {
      throw new Error('The service returned an invalid domain.');
    }
    return {
      domain: typeof row.domain === 'string' ? row.domain : '',
      blogName: typeof row.blog_name === 'string' ? row.blog_name : '',
      siteSlug: typeof row.site_slug === 'string' ? row.site_slug : '',
      type: typeof row.type === 'string' ? row.type : '',
      status: typeof row.domain_status?.status === 'string' ? row.domain_status.status : '',
      expiry: typeof row.expiry === 'string' && Number.isFinite(Date.parse(row.expiry)) ? row.expiry : '',
    };
  });
}

export function filterAccountDomains(domains: AccountDomain[], query: string, legacy: boolean = false): AccountDomain[] {
  const needle = (legacy ? query : query.trim()).toLowerCase();
  if (!needle) return domains;
  return domains.filter((domain: AccountDomain): boolean =>
    (legacy ? [domain.domain, domain.siteSlug] : [domain.domain, domain.blogName, domain.siteSlug, domain.status])
      .some((value: string): boolean => value.toLowerCase().includes(needle)));
}

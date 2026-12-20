import { DomainProposal } from './DomainSearch';
import { HttpReply } from './WordPress';

const PURCHASE_SITE_FIELDS = 'ID,URL,name,description,jetpack,jetpack_connection,visible,is_private,' +
  'options,plan,capabilities,quota,icon,meta,zendesk_site_meta,organization_id,was_ecommerce_trial,single_user_site';
export const PURCHASE_SITES_ROUTE = '/me/sites?fields=' + encodeURIComponent(PURCHASE_SITE_FIELDS);

export interface DomainPurchaseSite {
  id: number;
  name: string;
  address: string;
  offerPlans: boolean;
}

interface AccountSiteOptions { is_wpcom_atomic?: boolean; is_wpforteams_site?: boolean; }
interface AccountSitePlan { is_free?: boolean; }
interface AccountSiteCapabilities { manage_options?: boolean; }
interface AccountSiteRow {
  ID: number;
  URL: string;
  name?: string;
  visible?: boolean;
  jetpack_connection?: boolean;
  options?: AccountSiteOptions;
  plan?: AccountSitePlan;
  capabilities?: AccountSiteCapabilities;
}
interface AccountSiteReply { sites: AccountSiteRow[]; }

export function domainPurchaseSites(reply: HttpReply): DomainPurchaseSite[] {
  if (reply.status !== 200) throw new Error('Could not load sites for domain registration.');
  const data = JSON.parse(reply.body) as AccountSiteReply | null;
  if (!data || !Array.isArray(data.sites)) throw new Error('Invalid account sites response.');
  const sites: DomainPurchaseSite[] = [];
  const seen = new Set<number>();
  for (const row of data.sites) {
    if (!row || !Number.isSafeInteger(row.ID) || row.ID <= 0 || row.visible !== true ||
      seen.has(row.ID) || typeof row.URL !== 'string') continue;
    const address = /^https?:\/\/([a-z0-9.-]+(?::[0-9]+)?(?:\/[a-z0-9._~-]+)*)(?:\/)?$/i.exec(row.URL)?.[1] ?? '';
    if (!address || address.split('/').some((segment: string): boolean => segment === '.' || segment === '..')) continue;
    const wpcom = row.jetpack_connection !== true || row.options?.is_wpcom_atomic === true;
    sites.push({
      id: row.ID, name: typeof row.name === 'string' && row.name.trim() ? row.name : address, address,
      offerPlans: wpcom && row.plan?.is_free === true && row.capabilities?.manage_options === true &&
        row.options?.is_wpforteams_site !== true,
    });
    seen.add(row.ID);
  }
  return sites;
}

export interface DomainCart {
  key: string;
  domain: string;
  checkoutUrl: string;
}

export interface DomainCartRequest {
  route: string;
  body: string;
  checkoutUrl: string;
  siteId: number;
}

interface CartProduct {
  product_id: number;
  meta: string;
}

interface CartReply {
  blog_id: number;
  cart_key: string;
  products: CartProduct[];
}

interface CheckoutOutcome {
  cart_key: string;
  domain: string;
  outcome: string;
}

export function domainCartRequest(proposal: DomainProposal, site: DomainPurchaseSite | null): DomainCartRequest {
  if (!Number.isSafeInteger(proposal.productId) || proposal.productId <= 0 || proposal.domain.length > 253 ||
    !/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$/i.test(proposal.domain)) {
    throw new Error('Invalid domain proposal.');
  }
  let siteId = 0;
  let scope = 'no-site';
  let checkout = 'checkout/no-site?isDomainOnly=1';
  if (site !== null) {
    siteId = site.id;
    if (!Number.isSafeInteger(siteId) || siteId <= 0) {
      throw new Error('No eligible site for this domain.');
    }
    scope = String(siteId);
    checkout = site.offerPlans
      ? 'plans/yearly/' + site.address + '?domainAndPlanPackage=true&jetpackAppPlans=true'
      : 'checkout/' + site.address;
  }
  return {
    route: '/me/shopping-cart/' + scope,
    body: JSON.stringify({ temporary: false, products: [{
      product_id: proposal.productId, meta: proposal.domain, extra: { privacy: proposal.supportsPrivacy },
    }] }),
    checkoutUrl: 'https://wordpress.com/' + checkout,
    siteId,
  };
}

export function checkedDomainCart(reply: HttpReply, proposal: DomainProposal, request: DomainCartRequest): DomainCart {
  if (reply.status < 200 || reply.status >= 300) throw new Error('Could not add the domain to the cart.');
  const data = JSON.parse(reply.body) as CartReply | null;
  if (!data || data.blog_id !== request.siteId || typeof data.cart_key !== 'string' || !/^[a-zA-Z0-9_-]{1,120}$/.test(data.cart_key) ||
    !Array.isArray(data.products) || !data.products.some((row: CartProduct): boolean =>
      !!row && row.product_id === proposal.productId && row.meta === proposal.domain)) {
    throw new Error('The cart does not match the selected domain.');
  }
  return { key: data.cart_key, domain: proposal.domain, checkoutUrl: request.checkoutUrl };
}

export interface DomainCheckoutReturn {
  outcome: 'completed' | 'canceled';
  proof: string;
}

export function domainCheckoutReturn(address: string): DomainCheckoutReturn | null {
  const match = /^https:\/\/wordpress\.com\/checkout\/(thank-you|canceled)\/\?proof=([a-zA-Z0-9_-]{12,96})$/.exec(address);
  if (!match) return null;
  return { outcome: match[1] === 'thank-you' ? 'completed' : 'canceled', proof: match[2] };
}

export function checkedCheckoutOutcome(reply: HttpReply, cart: DomainCart, expected: string): string {
  if (reply.status < 200 || reply.status >= 300) throw new Error('Could not verify checkout.');
  const result = JSON.parse(reply.body) as CheckoutOutcome | null;
  if (!result || result.domain !== cart.domain || result.cart_key !== cart.key || result.outcome !== expected) {
    throw new Error('Checkout result does not match this cart.');
  }
  return result.outcome;
}

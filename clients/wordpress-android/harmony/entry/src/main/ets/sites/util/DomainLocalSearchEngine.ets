import { ManagedDomain } from '../viewmodel/DomainManagementPageViewModel';

export function filterManagedDomains(domains: ManagedDomain[], query: string): ManagedDomain[] {
  const trimmed = query.trim();
  if (trimmed.length === 0) {
    return domains;
  }
  const q = trimmed.toLowerCase();
  return domains.filter((item: ManagedDomain) =>
    item.domain.toLowerCase().includes(q) ||
    item.siteName.toLowerCase().includes(q) ||
    item.status.toLowerCase().includes(q));
}
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { domainRepository } from '../repository/DomainRepository';
import { DomainModel } from '../model/SiteCreationDomainsPage/DomainModel';
import {
  CreateSiteButtonKind,
  DomainCostKind,
  DomainCostUiState,
  DomainErrorItemUiState,
  DomainListItemUiState,
  DomainListItemType,
  DomainTagKind,
  DomainV1AvailableItemUiState,
  DomainV2ItemUiState,
  DomainsUiContentKind,
  DomainsUiContentState,
} from '../model/SiteCreationDomainsPage/ListItemUiState';

const THROTTLE_DELAY_MS: number = 500;
/** TODO(data-layer): wire PlansInSiteCreationFeatureConfig. */
const PLANS_IN_SITE_CREATION_ENABLED: boolean = true;

function sanitizeDomainQuery(query: string): string {
  return query.toLowerCase().replace(/[^a-z0-9-]/g, '');
}

function splitDomainName(full: string): { name: string; suffix: string } {
  const dotIndex: number = full.indexOf('.');
  if (dotIndex < 0) {
    return { name: full, suffix: '' };
  }
  return { name: full.substring(0, dotIndex), suffix: full.substring(dotIndex) };
}

function sortDomains(domains: DomainModel[]): DomainModel[] {
  const paid: DomainModel[] = domains.filter((d: DomainModel) => !d.isFree);
  const free: DomainModel[] = domains.filter((d: DomainModel) => d.isFree);
  return [...paid.slice(0, 2), ...free, ...paid.slice(2)];
}

function suggestionsToModels(query: string, suggestions: Array<{
  domain: string; cost: string; productId: number; supportsPrivacy: boolean; isFree: boolean;
}>): DomainModel[] {
  const prefix = sanitizeDomainQuery(query);
  const withMatch = suggestions.filter((s) => sanitizeDomainQuery(s.domain).startsWith(prefix));
  const rest = suggestions.filter((s) => !sanitizeDomainQuery(s.domain).startsWith(prefix));
  const ordered = [...withMatch, ...rest];
  return sortDomains(ordered.map((s) => new DomainModel({
    domainName: s.domain,
    isFree: s.isFree,
    cost: s.cost,
    productId: s.productId,
    supportsPrivacy: s.supportsPrivacy
  })));
}

@ObservedV2
export class SiteCreationDomainsPageViewModel {
  @Trace query: string = '';
  @Trace showHeader: boolean = true;
  @Trace showSearchProgress: boolean = false;
  @Trace showClearButton: boolean = false;
  @Trace showSearchDivider: boolean = false;
  @Trace contentState: DomainsUiContentState = new DomainsUiContentState();
  @Trace createSiteButtonKind: CreateSiteButtonKind | undefined = undefined;

  private selectedDomain: DomainModel | undefined = undefined;
  private fetchTimer: number | undefined = undefined;
  private started: boolean = false;
  private simulateNetworkError: boolean = false;

  start(): void {
    if (this.started) {
      return;
    }
    this.started = true;
    this.resetToInitial();
  }

  onQueryChanged(next: string): void {
    this.query = next;
    this.selectedDomain = undefined;
    this.createSiteButtonKind = undefined;
    this.clearFetchTimer();
    const trimmed: string = next.trim();
    if (trimmed.length === 0) {
      this.resetToInitial();
      return;
    }
    this.showHeader = false;
    this.showClearButton = true;
    this.showSearchDivider = false;
    this.showSearchProgress = true;
  this.contentState = {
      kind: DomainsUiContentKind.VISIBLE,
      showLegacyExample: false,
      showComposeExample: false,
      items: [],
      emptyMessageRes: undefined,
    };
    // TODO(data-layer): honor NetworkUtilsWrapper.isNetworkAvailable.
    this.fetchTimer = setTimeout(() => {
      this.onDomainsFetched(trimmed).then(() => {});
    }, THROTTLE_DELAY_MS);
  }

  onClearClicked(): void {
    this.query = '';
    this.clearFetchTimer();
    this.resetToInitial();
  }

  onDomainSelected(domain: DomainModel): void {
    this.selectedDomain = domain;
    this.refreshListItems(this.query.trim());
    this.updateCreateSiteButton();
  }

  onCreateSiteClicked(): DomainModel | undefined {
    return this.selectedDomain;
  }

  onRetryFetch(): void {
    const trimmed: string = this.query.trim();
    if (trimmed.length === 0) {
      return;
    }
    this.simulateNetworkError = false;
    this.onQueryChanged(trimmed);
  }

  /** Toggle for previews/tests without screenshots. */
  setSimulateNetworkError(enabled: boolean): void {
    this.simulateNetworkError = enabled;
  }

  nextStepAfterDomain(): string {
    return PLANS_IN_SITE_CREATION_ENABLED ? 'SiteCreationPlansPage' : 'SiteCreationProgressPage';
  }

  createSiteButtonLabel(): ResourceStr | undefined {
    if (this.createSiteButtonKind === undefined) {
      return undefined;
    }
    switch (this.createSiteButtonKind) {
      case CreateSiteButtonKind.FREE:
        return $r('app.string.site_creation_domain_button_continue_with_subdomain');
      case CreateSiteButtonKind.PAID:
        return $r('app.string.site_creation_domain_button_purchase_domain');
      case CreateSiteButtonKind.OLD:
        return $r('app.string.site_creation_domain_finish_button');
      default:
        return undefined;
    }
  }

  searchInputHint(): ResourceStr {
    return PLANS_IN_SITE_CREATION_ENABLED
      ? $r('app.string.site_creation_domain_search_input_hint')
      : $r('app.string.new_site_creation_search_domain_input_hint');
  }

  headerTitle(): ResourceStr {
    return $r('app.string.new_site_creation_domain_header_title');
  }

  headerSubtitle(): ResourceStr {
    return PLANS_IN_SITE_CREATION_ENABLED
      ? $r('app.string.site_creation_domain_header_subtitle')
      : $r('app.string.new_site_creation_domain_header_subtitle');
  }

  private clearFetchTimer(): void {
    if (this.fetchTimer !== undefined) {
      clearTimeout(this.fetchTimer);
      this.fetchTimer = undefined;
    }
  }

  private resetToInitial(): void {
    this.selectedDomain = undefined;
    this.createSiteButtonKind = undefined;
    this.showHeader = true;
    this.showClearButton = false;
    this.showSearchDivider = false;
    this.showSearchProgress = false;
    this.contentState = {
      kind: DomainsUiContentKind.INITIAL,
      showLegacyExample: !PLANS_IN_SITE_CREATION_ENABLED,
      showComposeExample: PLANS_IN_SITE_CREATION_ENABLED,
      items: [],
      emptyMessageRes: undefined,
    };
  }

  private async onDomainsFetched(trimmedQuery: string): Promise<void> {
    this.showSearchProgress = false;
    if (!isNetworkAvailable()) {
      this.contentState = {
        kind: DomainsUiContentKind.VISIBLE,
        showLegacyExample: false,
        showComposeExample: false,
        items: [
          new DomainErrorItemUiState({
            messageRes: $r('app.string.no_network_message'),
            onRetry: () => this.onRetryFetch(),
          }),
        ],
        emptyMessageRes: undefined,
      };
      return;
    }
    if (this.simulateNetworkError) {
      this.contentState = {
        kind: DomainsUiContentKind.VISIBLE,
        showLegacyExample: false,
        showComposeExample: false,
        items: [
          new DomainErrorItemUiState({
            messageRes: $r('app.string.site_creation_fetch_suggestions_error_unknown'),
            onRetry: () => this.onRetryFetch(),
          }),
        ],
        emptyMessageRes: undefined,
      };
      this.showSearchDivider = false;
      return;
    }
    const outcome = await domainRepository.fetchDomainSuggestions(trimmedQuery, PLANS_IN_SITE_CREATION_ENABLED);
    if (outcome.kind === 'invalid_query') {
      this.contentState = {
        kind: DomainsUiContentKind.EMPTY,
        emptyMessageRes: $r('app.string.new_site_creation_empty_domain_list_message'),
        showLegacyExample: false,
        showComposeExample: false,
        items: [],
      };
      return;
    }
    if (outcome.kind === 'error') {
      this.contentState = {
        kind: DomainsUiContentKind.VISIBLE,
        showLegacyExample: false,
        showComposeExample: false,
        items: [
          new DomainErrorItemUiState({
            messageRes: $r('app.string.site_creation_fetch_suggestions_error_unknown'),
            onRetry: () => this.onRetryFetch(),
          }),
        ],
        emptyMessageRes: undefined,
      };
      return;
    }
    const suggestions = outcome.kind === 'success' ? outcome.domains : [];
    const domains: DomainModel[] = suggestionsToModels(trimmedQuery, suggestions);
    if (domains.length === 0) {
      this.contentState = {
        kind: DomainsUiContentKind.EMPTY,
        emptyMessageRes: $r('app.string.new_site_creation_empty_domain_list_message'),
        showLegacyExample: false,
        showComposeExample: false,
        items: [],
      };
      this.showSearchDivider = false;
      return;
    }
    this.showSearchDivider = true;
    this.refreshListItems(trimmedQuery, domains);
  }

  private refreshListItems(trimmedQuery: string, domains?: DomainModel[]): void {
    const data: DomainModel[] = domains ?? [];
    const items: DomainListItemUiState[] = this.buildListItems(trimmedQuery, data);
    this.contentState = {
      kind: DomainsUiContentKind.VISIBLE,
      showLegacyExample: false,
      showComposeExample: false,
      items,
      emptyMessageRes: undefined,
    };
  }

  private buildListItems(trimmedQuery: string, data: DomainModel[]): DomainListItemUiState[] {
    if (PLANS_IN_SITE_CREATION_ENABLED) {
      return data.map((domain: DomainModel, index: number) => {
        const tags: DomainTagKind[] = [];
        if (index === 0) {
          tags.push(DomainTagKind.RECOMMENDED);
        } else if (index === 1) {
          tags.push(DomainTagKind.BEST_ALTERNATIVE);
        }
        const cost: DomainCostUiState = domain.isFree
          ? new DomainCostUiState(DomainCostKind.FREE)
          : new DomainCostUiState(DomainCostKind.PAID, domain.cost);
        return new DomainV2ItemUiState({
          domainName: domain.domainName,
          cost,
          isSelected: this.selectedDomain?.domainName === domain.domainName,
          tags,
          onClick: () => this.onDomainSelected(domain),
        });
      });
    }
    const items: DomainListItemUiState[] = [];
    const unavailable: DomainV1AvailableItemUiState | undefined = this.buildUnavailableRow(trimmedQuery, data);
    if (unavailable !== undefined) {
      items.push(unavailable);
    }
    data.forEach((domain: DomainModel) => {
      const parts = splitDomainName(domain.domainName);
      items.push(new DomainV1AvailableItemUiState({
        name: parts.name,
        domainSuffix: parts.suffix,
        checked: this.selectedDomain?.domainName === domain.domainName,
        onClick: () => this.onDomainSelected(domain),
      }));
    });
    return items;
  }

  private buildUnavailableRow(query: string, data: DomainModel[]): DomainV1AvailableItemUiState | undefined {
    if (data.length === 0) {
      return undefined;
    }
    const sanitized: string = sanitizeDomainQuery(query);
    const available: boolean = data.some((d: DomainModel) => d.domainName.startsWith(`${sanitized}.`));
    if (available) {
      return undefined;
    }
    return new DomainV1AvailableItemUiState({
      name: sanitized,
      domainSuffix: '.wordpress.com',
      checked: false,
      unavailableSubtitle: $r('app.string.new_site_creation_unavailable_domain'),
    });
  }

  private updateCreateSiteButton(): void {
    if (this.selectedDomain === undefined) {
      this.createSiteButtonKind = undefined;
      return;
    }
    if (PLANS_IN_SITE_CREATION_ENABLED) {
      this.createSiteButtonKind = this.selectedDomain.isFree ? CreateSiteButtonKind.FREE : CreateSiteButtonKind.PAID;
    } else {
      this.createSiteButtonKind = CreateSiteButtonKind.OLD;
    }
  }
}
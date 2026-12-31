export interface DomainDetailsArgs {
  domain?: string;
  detailUrl?: string;
  picked_domain_key?: string;
  url_to_load?: string;
}

@ObservedV2
export class DomainManagementDetailsPageViewModel {
  @Trace domain: string = '';
  @Trace url: string = '';
  @Trace loading: boolean = false;
  @Trace failed: boolean = false;

  initialize(args: DomainDetailsArgs): void {
    this.domain = args?.domain ?? args?.picked_domain_key ?? '';
    this.url = args?.detailUrl ?? args?.url_to_load ?? '';
    this.failed = !this.allowed(this.url);
    this.loading = !this.failed;
  }

  allowed(url: string): boolean {
    if (!this.domain || !/^[A-Za-z0-9.-]+$/.test(this.domain)) {
      return false;
    }
    const match = /^https:\/\/([\w.-]+\.)?wordpress\.com(?::443)?(\/[^?#]*)(?:[?#].*)?$/i.exec(url);
    if (!match) {
      return false;
    }
    const path = match[2];
  const prefix = `/domains/manage/all/${this.domain}/`;
    return path.startsWith(`${prefix}edit/`) ||
      path.startsWith(`${prefix}transfer/in/`) ||
      path.startsWith(`${prefix}redirect/`);
  }
}

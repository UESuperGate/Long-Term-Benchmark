import { MountedDomainPageOwner, DomainPageRuntime } from './DomainPageOwner';

class ProposalUiRow {
  productId: number = 0;
  domain: string = '';
  price: string = '';
}

function emptyEvent(): Record<string, Object> { return JSON.parse('{}') as Record<string, Object>; }
function filterEvent(query: string): Record<string, Object> {
  const event = emptyEvent();
  event['query'] = query;
  return event;
}
function domainEvent(domain: string): Record<string, Object> {
  const event = emptyEvent();
  event['domain'] = domain;
  return event;
}
function detailsNavEvent(requestedUrl: string): Record<string, Object> {
  const event = emptyEvent();
  event['requestedUrl'] = requestedUrl;
  return event;
}

@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') liveSummary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State summary: string = 'Loading domains';
  @State listState: string = '';
  @State hasAfterClear: boolean = false;
  @State visibleDomains: string[] = [];
  @State proposals: ProposalUiRow[] = [];
  @State purchaseActive: boolean = false;
  @State purchaseUiState: string = '';
  @State selectedDomain: string = '';
  @State detailsActive: boolean = false;
  @State managedDomain: string = '';
  @State containedUrl: string = '';
  @State filterText: string = '';
  @State detailsUrlText: string = '';

  private owner: MountedDomainPageOwner = DomainPageRuntime.createOwner();
  private suppressFilterSync: boolean = false;
  private lastFilterQuery: string = '';

  aboutToAppear(): void {
    void this.syncFromOwner('init');
  }

  onSnapshotChanged(): void {
    this.applyOwnerState();
  }

  private async syncFromOwner(step: string): Promise<void> {
    await this.owner.waitUntilReady();
    this.applyOwnerState();
    const text = JSON.stringify(this.owner.currentState());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
  }

  private applyOwnerState(): void {
    const snap = this.owner.currentState();
    this.summary = JSON.stringify(snap);
    this.listState = typeof snap['listState'] === 'string' ? (snap['listState'] as string) : '';
    const afterClear = snap['afterClear'] as Record<string, Object> | undefined;
    this.hasAfterClear = afterClear !== undefined;
    if (afterClear !== undefined && Array.isArray(afterClear['visibleDomains'])) {
      this.visibleDomains = (afterClear['visibleDomains'] as string[]).slice();
    } else if (Array.isArray(snap['visibleDomains'])) {
      this.visibleDomains = (snap['visibleDomains'] as string[]).slice();
    } else {
      this.visibleDomains = [];
    }

    const rawProposals = this.owner.uiProposals();
    const mapped: ProposalUiRow[] = [];
    for (let i = 0; i < rawProposals.length; i++) {
      const src = rawProposals[i];
      const row = new ProposalUiRow();
      row.productId = typeof src['productId'] === 'number' ? (src['productId'] as number) : 0;
      row.domain = typeof src['domain'] === 'string' ? (src['domain'] as string) : '';
      row.price = typeof src['price'] === 'string' ? (src['price'] as string) : '';
      mapped.push(row);
    }
    this.proposals = mapped;

    const dest = typeof snap['destination'] === 'string' ? (snap['destination'] as string) : '';
    this.purchaseUiState = typeof snap['purchaseUiState'] === 'string' ? (snap['purchaseUiState'] as string) : '';
    this.purchaseActive = this.owner.uiPurchaseActive() || dest === 'purchase_domain' || this.purchaseUiState.length > 0;
    const sel = this.owner.uiSelectedProposal();
    this.selectedDomain = typeof sel['domain'] === 'string' ? (sel['domain'] as string) : '';

    this.containedUrl = this.owner.uiContainedUrl();
    this.managedDomain = this.owner.uiManagedDomain();
    this.detailsActive = this.owner.uiDetailsActive() || this.containedUrl.length > 0;
  }

  private async invokeUi(name: string, event: Record<string, Object>): Promise<void> {
    await this.owner.invoke(name, event);
    await this.syncFromOwner(name);
  }

  build() {
    Column({ space: 10 }) {
      Text('All Domains').fontSize(22).fontWeight(FontWeight.Bold).width('100%')
      Text(this.liveStep).fontSize(11).fontColor('#3366CC').width('100%')

      Row({ space: 10 }) {
        Button('Open All Domains')
          .id('open_domain_management_btn')
          .height(36)
          .fontSize(12)
          .onClick(() => void this.invokeUi('openDomainManagement', emptyEvent()))
        Button('Add domain')
          .id('add_domain_btn')
          .height(36)
          .fontSize(12)
          .enabled(this.listState === 'complete' || this.listState === 'empty')
          .onClick(() => void this.invokeUi('tapAddDomain', emptyEvent()))
      }.width('100%')

      Scroll() {
        Column({ space: 10 }) {
          if (this.listState === 'empty') {
            Column({ space: 8 }) {
              Text('No domains found').fontSize(14).width('100%')
              Button('Find a domain')
                .id('find_domain_btn')
                .height(36)
                .fontSize(12)
                .onClick(() => void this.invokeUi('tapFindDomain', emptyEvent()))
            }.width('100%').padding(8).backgroundColor('#F7F7F7')
          }

          if (this.listState === 'error') {
            Column({ space: 8 }) {
              Text('Error loading domains').fontSize(14).fontColor('#B00020').width('100%')
              Button('Retry')
                .id('retry_btn')
                .height(36)
                .fontSize(12)
                .onClick(() => void this.invokeUi('tapRetry', emptyEvent()))
            }.width('100%').padding(8).backgroundColor('#FFF2F2')
          }

          if (this.listState === 'complete' || this.listState === 'filtered' || this.hasAfterClear) {
            Column({ space: 8 }) {
              Row({ space: 8 }) {
                TextInput({ text: this.filterText, placeholder: 'Filter domains' })
                  .id('local_filter_input')
                  .height(40)
                  .fontSize(13)
                  .layoutWeight(1)
                  .enterKeyType(EnterKeyType.Search)
                  .onChange((value: string) => {
                    this.filterText = value;
                  })
                  .onSubmit(() => {
                    const value = this.filterText;
                    if (this.suppressFilterSync || value === this.lastFilterQuery) {
                      return;
                    }
                    this.lastFilterQuery = value;
                    void this.invokeUi('enterLocalFilter', filterEvent(value));
                  })
                Button('Clear')
                  .id('clear_filter_btn')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    this.suppressFilterSync = true;
                    this.filterText = '';
                    this.lastFilterQuery = '';
                    this.suppressFilterSync = false;
                    void this.invokeUi('clearLocalFilter', emptyEvent());
                  })
              }.width('100%')

              ForEach(this.visibleDomains, (domain: string) => {
                Text(domain).fontSize(13).width('100%').padding(4)
              }, (domain: string, index: number) => `${index}:${domain}`)
            }.width('100%').padding(8).backgroundColor('#F4F8F2')
          }

          if (this.proposals.length > 0) {
            Column({ space: 8 }) {
              Text('Search Proposals').fontSize(14).fontWeight(FontWeight.Medium).width('100%')
              ForEach(this.proposals, (row: ProposalUiRow) => {
                Button(row.price.length > 0 ? `${row.domain} (${row.price})` : row.domain)
                  .id(`proposal_row_${row.domain}`)
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => void this.invokeUi('tapProposedDomain', domainEvent(row.domain)))
              }, (row: ProposalUiRow) => `${row.productId}:${row.domain}:${row.price}`)
            }.width('100%').padding(8).backgroundColor('#EEF4FF')
          }

          if (this.purchaseActive) {
            Column({ space: 8 }) {
              Text(`Purchase ${this.selectedDomain}: ${this.purchaseUiState}`).fontSize(13).width('100%')
              if (this.purchaseUiState === 'error_submitting_cart') {
                Button('Acknowledge Error')
                  .id('acknowledge_cart_error_btn')
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => void this.invokeUi('acknowledgeCartError', emptyEvent()))
              } else {
                Button('Just a domain')
                  .id('new_domain_only_btn')
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => void this.invokeUi('selectNewDomainMode', emptyEvent()))
              }
            }.width('100%').padding(8).backgroundColor('#FFF8EC')
          }

          if (this.detailsActive) {
            Column({ space: 8 }) {
              Text(`Details [${this.managedDomain}]: ${this.containedUrl}`).fontSize(12).width('100%')
              TextInput({ text: this.detailsUrlText, placeholder: 'Details URL' })
                .id('details_url_input')
                .height(40)
                .fontSize(12)
                .width('100%')
                .onChange((value: string) => {
                  this.detailsUrlText = value;
                })
              Button('Open URL')
                .id('details_navigate_btn')
                .width('100%')
                .height(36)
                .fontSize(12)
                .onClick(() => {
                  const targetUrl = this.detailsUrlText;
                  this.detailsUrlText = '';
                  void this.invokeUi('requestDetailsNavigation', detailsNavEvent(targetUrl));
                })
            }.width('100%').padding(8).backgroundColor('#F5F2FA')
          }

          Text(this.summary).fontSize(12).width('100%')
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(16)
  }
}

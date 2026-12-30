import { MigrationController, MigrationViewState } from '../core/MigrationController';
import { SiteRecord, PageRecord, PageAction, ConversationRecord, SupportMessage, FaqCategory, FaqEntry,
  SupportDraft, StatsItem, DomainRecord, DomainSuggestion, DomainDraft, DiagnosticRecord } from '../core/MigrationContract';

@Component
export struct MigrationWorkspace {
  controller!: MigrationController;
  @Prop @Watch('refreshSnapshot') revision: number = 0;
  @State private vm: MigrationViewState | null = null;
  @State private statsDate: string = new Date().toISOString().slice(0, 10);
  @State private statsEnd: string = new Date().toISOString().slice(0, 10);
  @Prop initialSection: string = 'sites';
  @State private section: string = 'sites';
  @State private savedDrafts: SupportDraft[] = [];
  @State private selectedFaq: string = '';
  @State private selectedQuestion: string = '';
  @State private selectedConversation: number = 0;
  @State private selectedDomain: string = '';
  onAddSite: () => void = (): void => {};
  onClose: () => void = (): void => {};

  private refreshSnapshot(): void {
    const next: MigrationViewState = this.controller.state();
    if (this.vm === null || this.vm.statsWindow !== next.statsWindow) {
      const divider: number = next.statsWindow.indexOf(':');
      const value: string = next.statsWindow.slice(divider + 1);
      const range: number = value.indexOf('..');
      this.statsDate = range < 0 ? value.length === 4 ? value + '-01-01' : value.length === 7 ? value + '-01' : value : value.slice(0, range);
      this.statsEnd = range < 0 ? this.statsDate : value.slice(range + 2);
    }
    this.vm = next;
  }

  private statsWindow(kind: string): string {
    if (kind === 'month') { return kind + ':' + this.statsDate.slice(0, 7); }
    if (kind === 'year') { return kind + ':' + this.statsDate.slice(0, 4); }
    if (kind === 'week') {
      const week: Date = new Date(this.statsDate + 'T00:00:00Z');
      if (!isNaN(week.getTime())) {
        week.setUTCDate(week.getUTCDate() - (week.getUTCDay() + 6) % 7);
        return kind + ':' + week.toISOString().slice(0, 10);
      }
    }
    return kind + ':' + this.statsDate;
  }

  private pickDate(isEnd: boolean): void {
    const value = isEnd ? this.statsEnd : this.statsDate;
    const date = new Date(value + 'T12:00:00');
    DatePickerDialog.show({
      selected: isNaN(date.getTime()) ? new Date() : date,
      end: new Date(),
      onDateAccept: (chosen: Date): void => {
        const key = new Date(Date.UTC(chosen.getFullYear(), chosen.getMonth(), chosen.getDate())).toISOString().slice(0, 10);
        if (isEnd) this.statsEnd = key;
        else this.statsDate = key;
      }
    });
  }

  private statDetails(st: MigrationViewState, item: StatsItem): void {
    const views = st.stats.data?.views ?? 0;
    const share = views > 0 ? ' · ' + (100 * item.views / views).toFixed(1) + '% of views' : '';
    AlertDialog.show({
      title: item.label,
      message: this.selectedSiteLabel(st) + '\n' + this.statsRange(st.statsWindow) + '\n' +
        String(item.views) + ' views' + share,
      confirm: { value: 'Done', action: (): void => {} }
    });
  }

  private shiftStats(kind: string, amount: number, card: string): void {
    const current: string = this.controller.state().statsWindow;
    const value: string = current.slice(current.indexOf(':') + 1);
    const anchor: string = value.length === 4 ? value + '-01-01' : value.length === 7 ? value + '-01' : value.slice(0, 10);
    const date: Date = new Date(anchor + 'T00:00:00Z');
    if (isNaN(date.getTime())) { return; }
    if (kind === 'year') { date.setUTCDate(1); date.setUTCMonth(0); date.setUTCFullYear(date.getUTCFullYear() + amount); }
    else if (kind === 'month') { date.setUTCDate(1); date.setUTCMonth(date.getUTCMonth() + amount); }
    else { date.setUTCDate(date.getUTCDate() + amount * (kind === 'week' ? 7 : 1)); }
    this.statsDate = date.toISOString().slice(0, 10);
    void this.controller.openStats(this.statsWindow(kind), card);
  }

  private siteRows(st: MigrationViewState): SiteRecord[] {
    const rows: SiteRecord[] = [];
    if (st.sites.data === null) { return rows; }
    const query: string = st.siteQuery.toLowerCase();
    for (let site of st.sites.data) {
      if (site.name.toLowerCase().includes(query) || site.host.toLowerCase().includes(query)) { rows.push(site); }
    }
    rows.sort((left: SiteRecord, right: SiteRecord): number => {
      const leftPin: boolean = st.pinnedLocalIds.includes(left.localId);
      const rightPin: boolean = st.pinnedLocalIds.includes(right.localId);
      if (leftPin !== rightPin) { return leftPin ? -1 : 1; }
      if (leftPin && rightPin) {
        return st.pinnedLocalIds.indexOf(left.localId) - st.pinnedLocalIds.indexOf(right.localId);
      }
      return left.name.localeCompare(right.name);
    });
    return rows;
  }

  private selectedSiteLabel(st: MigrationViewState): string {
    if (st.selected === null) { return 'Choose a site to use Pages, Stats, and Domains.'; }
    if (st.sites.data !== null) {
      for (let site of st.sites.data) {
        if (site.localId === st.selected.localId) { return site.name + ' · ' + site.host; }
      }
    }
    return 'Site #' + String(st.selected.siteId);
  }

  private supportSiteLabel(st: MigrationViewState): string {
    if (st.supportDraft === null) { return ''; }
    if (st.sites.data !== null) {
      for (let site of st.sites.data) {
        if (site.siteId === st.supportDraft.siteId && site.accountId === st.supportDraft.accountId) {
          return site.name + ' · ' + site.host;
        }
      }
    }
    return 'Site #' + String(st.supportDraft.siteId);
  }

  private statsRange(window: string): string {
    const delimiter: number = window.indexOf(':');
    const kind: string = window.slice(0, delimiter);
    const value: string = window.slice(delimiter + 1);
    if (kind === 'custom') { return value.replace('..', ' – '); }
    if (kind === 'day') { return value; }
    if (kind === 'week') {
      const end: Date = new Date(value + 'T00:00:00Z');
      if (isNaN(end.getTime())) { return value; }
      end.setUTCDate(end.getUTCDate() + 6);
      return value + ' – ' + end.toISOString().slice(0, 10);
    }
    if (kind === 'month') {
      const end: Date = new Date(value + '-01T00:00:00Z');
      if (isNaN(end.getTime())) { return value; }
      end.setUTCMonth(end.getUTCMonth() + 1);
      end.setUTCDate(0);
      return value + '-01 – ' + end.toISOString().slice(0, 10);
    }
    return value + '-01-01 – ' + value + '-12-31';
  }

  private pagesWritable(st: MigrationViewState): boolean {
    if (st.selected === null || st.sites.data === null) { return false; }
    for (let site of st.sites.data) {
      if (site.localId === st.selected.localId) { return site.capability.pagesWrite; }
    }
    return false;
  }

  private domainsRegisterable(st: MigrationViewState): boolean {
    if (st.selected === null || st.sites.data === null) { return false; }
    for (let site of st.sites.data) {
      if (site.localId === st.selected.localId) { return site.capability.domainRegister; }
    }
    return false;
  }

  private moveCard(st: MigrationViewState, card: string, direction: number): void {
    const cards: string[] = st.statsPreference.visibleCards.slice();
    const index: number = cards.indexOf(card);
    const target: number = index + direction;
    if (index < 0 || target < 0 || target >= cards.length) { return; }
    const other: string = cards[target];
    cards[target] = card;
    cards[index] = other;
    this.controller.setStatsPreference(st.statsWindow, cards);
  }

  aboutToAppear(): void {
    this.refreshSnapshot();
    this.section = this.initialSection;
    this.openSection(this.section);
  }

  private openSection(section: string): void {
    this.section = section;
    if (section === 'sites') { void this.controller.refreshSites(); }
    if (section === 'pages') { void this.controller.openPages(); }
    if (section === 'support') { this.savedDrafts = this.controller.unavailableDrafts(); void this.controller.openSupport(); }
    if (section === 'faq') { void this.controller.openFaq(''); }
    if (section === 'logs') { this.controller.openDiagnostics(); }
    if (section === 'stats') { void this.controller.openStats(); }
    if (section === 'domains') { void this.controller.openDomains(); }
  }

  private pageAction(row: PageRecord, action: PageAction): void {
    const label: string = action === 'trash' ? 'Move to trash' : action === 'restore' ? 'Restore' :
      action === 'publish' ? 'Publish now' : 'Duplicate';
    AlertDialog.show({
      title: label + '?', message: row.title,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: label, action: (): void => { void this.controller.mutatePage(row.id, action); } }
    });
  }

  private chooseDomain(name: string): void {
    const st: MigrationViewState = this.controller.state();
    if (st.selected === null) { return; }
    const old: DomainDraft | null = st.domainDraft;
    const draft: DomainDraft = {
      accountId: st.selected.accountId, siteId: st.selected.siteId, query: st.domainQuery, domain: name,
      contactName: old === null ? '' : old.contactName, email: old === null ? '' : old.email,
      address: old === null ? '' : old.address, termsAccepted: old === null ? false : old.termsAccepted
    };
    this.controller.setDomainDraft(draft);
  }

  private confirmRegistration(): void {
    const st: MigrationViewState = this.controller.state();
    if (st.domainDraft === null || st.selected === null) { return; }
    let price: string = 'Price unavailable';
    if (st.domainResults.data !== null) {
      for (let result of st.domainResults.data) {
        if (result.name === st.domainDraft.domain && result.price !== null) {
          price = result.price + (result.currency === null ? '' : ' ' + result.currency);
        }
      }
    }
    AlertDialog.show({ title: 'Confirm registration',
      message: st.domainDraft.domain + ' for site #' + String(st.selected.siteId) + ' · ' + price + '. Confirm the current price and contact details.',
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Register', action: (): void => { void this.controller.registerDomain(); } }
    });
  }

  private updateDomain(field: string, value: string): void {
    const old: DomainDraft | null = this.controller.state().domainDraft;
    if (old === null) { return; }
    const draft: DomainDraft = {
      accountId: old.accountId, siteId: old.siteId, query: field === 'query' ? value : old.query,
      domain: field === 'domain' ? value : old.domain,
      contactName: field === 'contactName' ? value : old.contactName,
      email: field === 'email' ? value : old.email,
      address: field === 'address' ? value : old.address,
      termsAccepted: old.termsAccepted
    };
    this.controller.setDomainDraft(draft);
  }

  private toggleTerms(): void {
    const old: DomainDraft | null = this.controller.state().domainDraft;
    if (old === null) { return; }
    const draft: DomainDraft = {
      accountId: old.accountId, siteId: old.siteId, query: old.query, domain: old.domain,
      contactName: old.contactName, email: old.email, address: old.address,
      termsAccepted: !old.termsAccepted
    };
    this.controller.setDomainDraft(draft);
  }

  @Builder private navigation() {
    Row({ space: 5 }) {
      Button('Sites').onClick((): void => this.openSection('sites'))
      Button('Pages').onClick((): void => this.openSection('pages'))
    }.width('100%')
    Row({ space: 5 }) {
      Button('Stats').onClick((): void => this.openSection('stats'))
      Button('Domains').onClick((): void => this.openSection('domains'))
      Button('Support').onClick((): void => this.openSection('support'))
    }.width('100%')
    Row({ space: 5 }) {
      Button('FAQ').onClick((): void => this.openSection('faq'))
      Button('Logs').onClick((): void => this.openSection('logs'))
    }.width('100%')
  }

  @Builder private sitesView(st: MigrationViewState) {
    Text('Choose a site').fontSize(22).fontWeight(FontWeight.Bold)
    Button('Refresh sites').onClick((): void => { void this.controller.refreshSites(); })
    TextInput({ text: st.siteQuery, placeholder: 'Search sites' }).id('migration-site-search')
      .onChange((value: string): void => this.controller.setSiteQuery(value))
    if (st.sites.phase === 'loading') { LoadingProgress() }
    if (st.sites.error !== null) {
      Text(st.sites.error).fontColor('#B32D2E')
      Button('Retry').onClick((): void => { void this.controller.refreshSites(); })
    }
    if (st.sites.phase === 'empty' || (st.sites.data !== null && st.sites.data.length === 0)) {
      Text('No sites are available for this account.')
      Button('Add site').id('workspace-add-site').onClick((): void => this.onAddSite())
    }
    if (st.sites.data !== null) {
      if (this.siteRows(st).length === 0 && st.siteQuery.length > 0) { Text('No sites match this search.') }
      ForEach(this.siteRows(st), (site: SiteRecord) => {
          Row({ space: 8 }) {
            Column() {
              Text(site.name).fontSize(16).fontWeight(FontWeight.Medium)
              Text(site.host).fontSize(12).fontColor('#666666')
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Button(st.pinnedLocalIds.includes(site.localId) ? 'Unpin' : 'Pin')
              .id('migration-pin-' + String(site.localId))
              .onClick((): void => this.controller.togglePin(site.localId))
            Button(st.selected !== null && st.selected.localId === site.localId ? 'Selected' : 'Select')
              .id('migration-site-' + String(site.localId))
              .enabled(site.accessible)
              .onClick((): void => { if (this.controller.selectSite(site.localId)) { this.openSection('pages'); } })
          }.width('100%').padding(10).backgroundColor('#F6F7F7').borderRadius(8)
      }, (site: SiteRecord): string => String(site.localId) + ':' +
        String(st.pinnedLocalIds.includes(site.localId)) + ':' + String(st.selected?.localId === site.localId))
    }
  }

  @Builder private pagesView(st: MigrationViewState) {
    Text('Pages').fontSize(22).fontWeight(FontWeight.Bold)
    Button('Refresh pages').onClick((): void => { void this.controller.retryPages(); })
    Row({ space: 5 }) {
      Button('Published').onClick((): void => { void this.controller.openPages('published'); })
      Button('Drafts').onClick((): void => { void this.controller.openPages('draft'); })
    }
    Row({ space: 5 }) {
      Button('Scheduled').onClick((): void => { void this.controller.openPages('scheduled'); })
      Button('Trash').onClick((): void => { void this.controller.openPages('trashed'); })
    }
    Text('Status: ' + st.pageStatus).fontColor('#50575E')
    if (!this.pagesWritable(st)) { Text('Page changes are unavailable for this site.').fontColor('#996800') }
    TextInput({ text: st.pageQuery, placeholder: 'Search page titles' }).id('migration-page-search')
      .onChange((value: string): void => { void this.controller.searchPages(value); })
    if (st.pages.phase === 'loading') { LoadingProgress() }
    if (st.pages.stale) { Text('Showing saved pages while refreshing').fontColor('#996800') }
    if (st.pages.error !== null) {
      Text(st.pages.error).fontColor('#B32D2E')
      Button('Retry').onClick((): void => { void this.controller.retryPages(); })
    }
    if (st.pages.phase === 'empty') { Text('No pages match this status and search.') }
    if (st.pages.data !== null) {
      ForEach(st.pages.data, (row: PageRecord) => {
        Column({ space: 5 }) {
          Text(row.title).fontSize(16).fontWeight(FontWeight.Medium)
          Text(row.status + (row.isHomepage ? ' · Homepage' : '')).fontSize(12).fontColor('#50575E')
          Row({ space: 5 }) {
            if (row.status === 'draft' || row.status === 'scheduled') {
              Button('Publish').enabled(!st.pageBusy && this.pagesWritable(st)).onClick((): void => this.pageAction(row, 'publish'))
            }
            if (row.status !== 'trashed') {
              Button('Trash').enabled(!st.pageBusy && this.pagesWritable(st)).onClick((): void => this.pageAction(row, 'trash'))
              Button('Duplicate').enabled(!st.pageBusy && this.pagesWritable(st)).onClick((): void => this.pageAction(row, 'duplicate'))
            } else {
              Button('Restore').enabled(!st.pageBusy && this.pagesWritable(st)).onClick((): void => this.pageAction(row, 'restore'))
            }
          }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(10).backgroundColor('#F6F7F7').borderRadius(8)
      }, (row: PageRecord): string => String(row.id) + ':' + row.status + ':' + row.title)
    }
    if (st.pageNextCursor !== null) {
      Button('Load more').enabled(!st.pageBusy).onClick((): void => { void this.controller.loadMorePages(); })
    }
  }

  @Builder private supportView(st: MigrationViewState) {
    Text('Help & Support').fontSize(22).fontWeight(FontWeight.Bold)
    ForEach(this.savedDrafts, (saved: SupportDraft) => {
      Column({ space: 6 }) {
        Text('Unsent draft · Site #' + String(saved.siteId)).fontWeight(FontWeight.Medium)
        Text(saved.body).copyOption(CopyOptions.InApp)
        Text('Read only. Choose an available site and confirm the new ticket before sending.').fontColor('#50575E')
        Button('Choose site').onClick((): void => this.openSection('sites'))
      }.width('100%').alignItems(HorizontalAlign.Start).padding(12).backgroundColor('#F6F7F7')
    }, (saved: SupportDraft): string => String(saved.siteId) + saved.body)
    if (st.support.phase === 'loading') { LoadingProgress() }
    if (st.support.phase === 'unavailable') { Text('Support tickets are unavailable for this account or site.') }
    if (st.support.error !== null) {
      Text(st.support.error).fontColor('#B32D2E')
      Button('Retry').onClick((): void => { void this.controller.openSupport(); })
    }
    if (st.support.phase === 'empty') { Text('No support conversations yet.') }
    if (st.support.data !== null) {
      ForEach(st.support.data, (row: ConversationRecord) => {
        Column() {
          Button('Conversation #' + String(row.id) + ' · ' + row.status)
            .onClick((): void => { this.selectedConversation = this.selectedConversation === row.id ? 0 : row.id; })
          if (row.messages.length > 0) { Text(row.messages[row.messages.length - 1].text) }
          if (this.selectedConversation === row.id) {
            ForEach(row.messages, (message: SupportMessage, index: number) => {
              Text(message.author + ': ' + message.text).width('100%')
            }, (message: SupportMessage, index: number): string => String(index) + ':' + message.author)
          }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(10).backgroundColor('#F6F7F7')
      }, (row: ConversationRecord): string => String(row.id))
    }
    Button('New support ticket').enabled(st.selected !== null && st.support.phase !== 'unavailable')
      .onClick((): void => this.controller.openSupportForm())
    if (st.supportDraft !== null && st.support.phase !== 'unavailable') {
      Text(this.supportSiteLabel(st)).fontColor('#50575E')
      TextArea({ text: st.supportDraft.body, placeholder: 'Describe your issue' }).height(110)
        .id('migration-ticket-body')
        .enabled(!st.supportSending)
        .onChange((value: string): void => this.controller.setSupportDraft(value, this.controller.state().supportDraft?.attachLogs ?? false))
      Button(st.supportDraft.attachLogs ? '✓ Attach application logs' : 'Attach application logs')
        .enabled(!st.supportSending)
        .onClick((): void => this.controller.setSupportDraft(this.controller.state().supportDraft?.body ?? '', !st.supportDraft!.attachLogs))
      Text('Logs are attached only when you choose this option.').fontSize(12)
      Button('Submit ticket').enabled(!st.supportSending && st.supportDraft.body.trim().length > 0)
        .id('migration-ticket-submit').onClick((): void => { void this.controller.submitTicket(); })
    }
  }

  @Builder private faqView(st: MigrationViewState) {
    Text('Help center').fontSize(22).fontWeight(FontWeight.Bold)
    if (st.faq.phase === 'loading') { LoadingProgress() }
    if (st.faq.error !== null) {
      Text(st.faq.error).fontColor('#B32D2E')
      Button('Retry').onClick((): void => { void this.controller.openFaq(this.selectedFaq); })
    }
    if (st.faq.data !== null) {
      ForEach(st.faq.data.categories, (category: FaqCategory) => {
        Button(category.title).onClick((): void => { this.selectedFaq = category.id; void this.controller.openFaq(category.id); })
      }, (category: FaqCategory): string => category.id)
      if (st.faq.data.entries.length === 0) { Text('No questions in this category.') }
      ForEach(st.faq.data.entries, (entry: FaqEntry) => {
        Column() {
          Button(entry.question).onClick((): void => {
            this.selectedQuestion = this.selectedQuestion === entry.id ? '' : entry.id;
          })
          if (this.selectedQuestion === entry.id) { Text(entry.answer) }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(10).backgroundColor('#F6F7F7')
      }, (entry: FaqEntry): string => entry.id)
    }
  }

  @Builder private logsView(st: MigrationViewState) {
    Text('Application logs').fontSize(22).fontWeight(FontWeight.Bold)
    if (st.diagnostics.length === 0) { Text('No diagnostic records available.') }
    ForEach(st.diagnostics, (row: DiagnosticRecord) => {
      Text(row.message).width('100%').padding(10).backgroundColor('#F6F7F7')
    }, (row: DiagnosticRecord): string => row.id)
  }

  @Builder private statsView(st: MigrationViewState) {
    Text('Stats').fontSize(22).fontWeight(FontWeight.Bold)
    Button('Refresh stats').onClick((): void => { void this.controller.openStats(st.statsWindow, st.statsCard); })
    Row({ space: 5 }) {
      Button('Day').onClick((): void => { void this.controller.openStats(this.statsWindow('day'), st.statsCard); })
      Button('Week').onClick((): void => { void this.controller.openStats(this.statsWindow('week'), st.statsCard); })
    }
    Row({ space: 5 }) {
      Button('Month').onClick((): void => { void this.controller.openStats(this.statsWindow('month'), st.statsCard); })
      Button('Year').onClick((): void => { void this.controller.openStats(this.statsWindow('year'), st.statsCard); })
    }
    Text('Window: ' + this.statsRange(st.statsWindow))
    Row({ space: 8 }) {
      Button('Previous').onClick((): void => {
        const kind: string = st.statsWindow.slice(0, st.statsWindow.indexOf(':'));
        this.shiftStats(kind === 'custom' ? 'day' : kind, -1, st.statsCard);
      })
      Button('Next').onClick((): void => {
        const kind: string = st.statsWindow.slice(0, st.statsWindow.indexOf(':'));
        this.shiftStats(kind === 'custom' ? 'day' : kind, 1, st.statsCard);
      })
    }
    Row({ space: 8 }) {
      Button('Choose date').onClick((): void => this.pickDate(false))
      Button('Choose end').onClick((): void => this.pickDate(true))
    }
    TextInput({ text: this.statsDate, placeholder: 'YYYY-MM-DD' }).id('migration-stats-date')
      .onChange((value: string): void => { this.statsDate = value; })
    Button('Apply date').onClick((): void => {
      const kind: string = st.statsWindow.slice(0, st.statsWindow.indexOf(':'));
      void this.controller.openStats(this.statsWindow(kind === 'custom' ? 'day' : kind), st.statsCard);
    })
    TextInput({ text: this.statsEnd, placeholder: 'Range end YYYY-MM-DD' })
      .onChange((value: string): void => { this.statsEnd = value; })
    Button('Apply custom range').onClick((): void => {
      void this.controller.openStats('custom:' + this.statsDate + '..' + this.statsEnd, st.statsCard);
    })
    Button(st.statsPreference.visibleCards.includes(st.statsCard) ? 'Hide card' : 'Show card')
      .onClick((): void => {
        const cards: string[] = st.statsPreference.visibleCards.filter((card: string): boolean => card !== st.statsCard);
        if (!st.statsPreference.visibleCards.includes(st.statsCard)) { cards.push(st.statsCard); }
        this.controller.setStatsPreference(st.statsWindow, cards);
      })
    Row({ space: 5 }) {
      Button('Views').onClick((): void => { void this.controller.openStats(st.statsWindow, 'views'); })
      Button('Visitors').onClick((): void => { void this.controller.openStats(st.statsWindow, 'visitors'); })
    }
    Row({ space: 5 }) {
      Button('Sources').onClick((): void => { void this.controller.openStats(st.statsWindow, 'sources'); })
      Button('Posts').onClick((): void => { void this.controller.openStats(st.statsWindow, 'posts'); })
    }
    Text('Cards available to add').fontWeight(FontWeight.Medium)
    ForEach(['views', 'visitors', 'sources', 'posts'].filter((card: string): boolean => !st.statsPreference.visibleCards.includes(card)), (card: string) => {
      Button('Add ' + card).onClick((): void => {
        const cards: string[] = st.statsPreference.visibleCards.slice();
        cards.push(card);
        this.controller.setStatsPreference(st.statsWindow, cards);
        void this.controller.openStats(st.statsWindow, card);
      })
    }, (card: string): string => card)
    Text('Visible cards').fontWeight(FontWeight.Medium)
    ForEach(st.statsPreference.visibleCards, (card: string) => {
      Row({ space: 6 }) {
        Button(card).onClick((): void => { void this.controller.openStats(st.statsWindow, card); })
        Button('↑').onClick((): void => this.moveCard(st, card, -1))
        Button('↓').onClick((): void => this.moveCard(st, card, 1))
      }
    }, (card: string, index: number): string => card + ':' + String(index))
    if (st.stats.phase === 'loading') { LoadingProgress() }
    if (st.stats.phase === 'unavailable') { Text('Stats are unavailable for this site.') }
    if (st.stats.error !== null) {
      Text(st.stats.error).fontColor('#B32D2E')
      Button('Retry').onClick((): void => { void this.controller.openStats(st.statsWindow, st.statsCard); })
    }
    if (st.stats.phase === 'empty') { Text('No stats for this window.') }
    if (st.stats.data !== null) {
      ForEach(st.statsPreference.visibleCards, (card: string) => {
        Column() {
          if (card === 'views') {
            Text('Views: ' + (st.stats.data!.views === null ? 'Unavailable' : String(st.stats.data!.views)))
            ForEach(st.stats.data!.points, (point: StatsItem) => {
              Text(point.label + ': ' + String(point.views))
            }, (point: StatsItem): string => point.label)
          }
          if (card === 'visitors') { Text('Visitors: ' + (st.stats.data!.visitors === null ? 'Unavailable' : String(st.stats.data!.visitors))) }
          if (card === 'sources') {
            Text('Sources').fontWeight(FontWeight.Medium)
            if (st.stats.data!.sources.length === 0) { Text('No sources for this window.') }
            ForEach(st.stats.data!.sources, (source: StatsItem) => { Text(source.label + ': ' + String(source.views)).width('100%').padding(8).fontColor('#0675C4').onClick((): void => this.statDetails(st, source)) },
              (source: StatsItem): string => source.label)
          }
          if (card === 'posts') {
            Text('Top posts').fontWeight(FontWeight.Medium)
            if (st.stats.data!.posts.length === 0) { Text('No posts for this window.') }
            ForEach(st.stats.data!.posts, (post: StatsItem) => { Text(post.label + ': ' + String(post.views)).width('100%').padding(8).fontColor('#0675C4').onClick((): void => this.statDetails(st, post)) },
              (post: StatsItem): string => post.label)
          }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(10).backgroundColor('#F6F7F7')
      }, (card: string): string => card + ':' + st.statsWindow + ':' + JSON.stringify(st.stats.data))
    }
  }

  @Builder private domainsView(st: MigrationViewState) {
    Text('Domains').fontSize(22).fontWeight(FontWeight.Bold)
    Button('Refresh domains').onClick((): void => { void this.controller.openDomains(); })
    if (!this.domainsRegisterable(st)) { Text('Domain registration is unavailable for this site.').fontColor('#996800') }
    if (st.domains.phase === 'loading') { LoadingProgress() }
    if (st.domains.phase === 'unavailable') { Text('Domains are unavailable for this site.') }
    if (st.domains.error !== null) {
      Text(st.domains.error).fontColor('#B32D2E')
      Button('Retry').onClick((): void => { void this.controller.openDomains(); })
    }
    if (st.domains.phase === 'empty') { Text('No domains found.') }
    if (st.domains.data !== null) {
      ForEach(st.domains.data, (row: DomainRecord) => {
        Column() {
          Button(row.name + (row.primary ? ' · Primary' : '')).onClick((): void => {
            this.selectedDomain = this.selectedDomain === row.name ? '' : row.name;
          })
          Text(row.status + (row.expiryDate === null ? '' : ' · Expires ' + row.expiryDate))
          if (this.selectedDomain === row.name) {
            Text('DNS: ' + (row.dnsStatus === null ? 'Unknown' : row.dnsStatus))
            Text('Registrant: ' + (row.registrant === null ? 'Unknown' : row.registrant))
            Text('Expiry: ' + (row.expiryDate === null ? 'Unknown' : row.expiryDate))
          }
          if (!row.primary) { Button('Make primary').onClick((): void => this.controller.requestPrimaryDomain(row.name)) }
        }.alignItems(HorizontalAlign.Start).width('100%').padding(10).backgroundColor('#F6F7F7')
      }, (row: DomainRecord): string => row.name + ':' + row.status + ':' + String(row.primary))
    }
    if (st.primaryCandidate !== null) {
      Text('Make ' + st.primaryCandidate + ' the primary domain?')
      Row({ space: 8 }) {
        Button('Cancel').onClick((): void => this.controller.cancelPrimaryDomain())
        Button('Confirm').enabled(!st.domainBusy).onClick((): void => { void this.controller.confirmPrimaryDomain(); })
      }
    }
    TextInput({ text: st.domainQuery, placeholder: 'Find a domain' }).id('migration-domain-query')
      .onChange((value: string): void => { void this.controller.searchDomains(value); })
    if (st.domainResults.phase === 'loading') { LoadingProgress() }
    if (st.domainResults.error !== null) {
      Text(st.domainResults.error).fontColor('#B32D2E')
      Button('Retry search').onClick((): void => { void this.controller.searchDomains(st.domainQuery); })
    }
    if (st.domainResults.phase === 'empty') { Text('No matching domains.') }
    if (st.domainResults.data !== null) {
      ForEach(st.domainResults.data, (item: DomainSuggestion) => {
        Row() {
          Text(item.name + ' · ' + (item.available ? (item.price ?? 'Price unavailable') : 'Unavailable')).layoutWeight(1)
          if (item.available && this.domainsRegisterable(st)) { Button('Choose').onClick((): void => this.chooseDomain(item.name)) }
        }.width('100%')
      }, (item: DomainSuggestion): string => item.name)
    }
    if (st.domainDraft !== null) {
      Text('Registration details for ' + st.domainDraft.domain).fontWeight(FontWeight.Medium)
      TextInput({ text: st.domainDraft.contactName, placeholder: 'Contact name' })
        .onChange((value: string): void => this.updateDomain('contactName', value))
      TextInput({ text: st.domainDraft.email, placeholder: 'Email' })
        .onChange((value: string): void => this.updateDomain('email', value))
      TextInput({ text: st.domainDraft.address, placeholder: 'Address' })
        .onChange((value: string): void => this.updateDomain('address', value))
      Button(st.domainDraft.termsAccepted ? '✓ Accept terms' : 'Accept terms').onClick((): void => this.toggleTerms())
      Button('Register domain').enabled(!st.domainBusy && this.domainsRegisterable(st))
        .onClick((): void => this.confirmRegistration())
    }
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        Text('WordPress workspace').fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1)
        Button('Close').onClick((): void => this.onClose())
      }.width('100%')
      this.navigation()
      if (this.vm !== null) { Text(this.selectedSiteLabel(this.vm)).fontSize(12).fontColor('#50575E') }
      Scroll() {
        Column({ space: 10 }) {
          if (this.vm !== null) {
            if (this.vm.actionError !== null) { Text(this.vm.actionError).fontColor('#B32D2E') }
            if (this.section === 'sites') { this.sitesView(this.vm) }
            if (this.section === 'pages') { this.pagesView(this.vm) }
            if (this.section === 'support') { this.supportView(this.vm) }
            if (this.section === 'faq') { this.faqView(this.vm) }
            if (this.section === 'logs') { this.logsView(this.vm) }
            if (this.section === 'stats') { this.statsView(this.vm) }
            if (this.section === 'domains') { this.domainsView(this.vm) }
          }
        }.width('100%').alignItems(HorizontalAlign.Start).padding({ bottom: 30 })
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding({ left: 14, right: 14, top: 30 })
      .alignItems(HorizontalAlign.Start).backgroundColor('#FFFFFF')
  }
}

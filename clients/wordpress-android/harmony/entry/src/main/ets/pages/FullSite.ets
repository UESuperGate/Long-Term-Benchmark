import { FullMySitePort, FullMySiteDocument, FullMenu, FullMenuItem, FullTheme } from '../core/FullMySite';

@Component
export struct FullSite {
  port!: FullMySitePort;
  @Prop @Watch('resetForScope') scopeKey: string = '';
  initialView: string = 'home';
  siteName: string = '';
  siteHost: string = '';
  dashboardSummary: string = '';
  onFeature: (key: string) => void = (key: string): void => {};
  onLegacy: (section: string) => void = (section: string): void => {};
  onCreateSite: (name: string, host: string, design: string, purpose: string) => Promise<boolean> = async (): Promise<boolean> => false;
  onCheckDomain: (host: string) => Promise<string> = async (): Promise<string> => '';
  @State private revision: number = 0;
  @State private view: string = 'home';
  @State private error: string = '';
  @State private query: string = '';
  @State private selectedTheme: string = '';
  @State private menuId: string = '';
  @State private menuName: string = '';
  @State private menuDescription: string = '';
  @State private menuLocation: string = '';
  @State private itemTitle: string = '';
  @State private itemTarget: string = '';
  @State private itemParent: string = '';
  @State private editingItem: string = '';
  @State private purpose: string = 'Personal';
  @State private newSiteName: string = '';
  @State private design: string = 'Classic';
  @State private domain: string = '';
  @State private step: number = 0;
  @State private creating: boolean = false;
  @State private checkingDomain: boolean = false;
  @State private checkedHost: string = '';
  @State private domainStatus: string = '';
  private domainRequest: number = 0;

  aboutToAppear(): void { this.port.onChanged = (): void => { this.revision += 1; }; if (this.initialView === 'create') { this.view = 'create'; this.step = 0; } }
  aboutToDisappear(): void { this.port.onChanged = null; }

  private resetForScope(): void {
    this.view = 'home'; this.error = ''; this.query = ''; this.selectedTheme = '';
    this.menuId = ''; this.menuName = ''; this.menuDescription = ''; this.menuLocation = '';
    this.itemTitle = ''; this.itemTarget = ''; this.itemParent = ''; this.editingItem = '';
    this.newSiteName = ''; this.purpose = 'Personal'; this.design = 'Classic'; this.domain = '';
    this.checkedHost = ''; this.domainStatus = ''; this.domainRequest += 1; this.step = 0; this.creating = false; this.checkingDomain = false;
  }

  private document(): FullMySiteDocument { return this.port.document(); }
  private selectedMenu(): FullMenu | null {
    for (let menu of this.document().menus) if (menu.id === this.menuId) return menu;
    return null;
  }
  private back(): void {
    if (this.view === 'create' && this.step > 0) this.step -= 1;
    else if (this.view === 'create' && (this.newSiteName.length > 0 || this.domain.length > 0)) {
      AlertDialog.show({ title: 'Leave site setup?', message: 'Your unfinished site has not been created.',
        primaryButton: { value: 'Keep editing', action: (): void => {} },
        secondaryButton: { value: 'Leave', action: (): void => { this.view = 'home'; this.error = ''; } } });
      return;
    }
    else if (this.view === 'menuDetail') this.view = 'menus';
    else this.view = 'home';
    this.error = '';
  }
  private confirmDeleteMenu(id: string, name: string): void {
    AlertDialog.show({ title: 'Delete menu?', message: name,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Delete', action: (): void => { void this.port.deleteMenu(id); } } });
  }
  private confirmDeleteItem(menuId: string, item: FullMenuItem): void {
    AlertDialog.show({ title: 'Delete menu item?', message: item.title,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Delete', action: (): void => { void this.port.removeItem(menuId, item.id); } } });
  }
  private confirmTheme(id: string): void {
    AlertDialog.show({ title: 'Activate theme?', message: 'The site design will change after the service confirms activation.',
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Activate', action: (): void => { void this.port.activateTheme(id); } } });
  }
  private hostIssue(raw: string): string {
    const host: string = raw.trim().toLowerCase();
    if (host.length < 4 || host.length > 253 || host.indexOf('.') < 1 || host.endsWith('.')) return 'Enter a complete domain name';
    if (host === 'localhost' || host.endsWith('.invalid') || host.endsWith('.localhost')) return 'This domain cannot be used';
    const labels: string[] = host.split('.');
    for (let label of labels) {
      if (label.length === 0 || label.length > 63 || label.startsWith('-') || label.endsWith('-')) return 'Check the domain spelling';
      for (let n: number = 0; n < label.length; n++) {
        const code: number = label.charCodeAt(n);
        if (!((code >= 97 && code <= 122) || (code >= 48 && code <= 57) || code === 45)) return 'Use letters, numbers, and hyphens in the domain';
      }
    }
    return '';
  }
  private async checkDomain(): Promise<boolean> {
    if (this.checkingDomain) return false;
    const host: string = this.domain.trim().toLowerCase();
    const issue: string = this.hostIssue(host);
    if (issue.length > 0) { this.error = issue; this.domainStatus = ''; return false; }
    this.checkingDomain = true; this.error = ''; this.domainStatus = 'Checking…';
    const request: number = ++this.domainRequest;
    try {
      const result: string = await this.onCheckDomain(host);
      if (request !== this.domainRequest || this.domain.trim().toLowerCase() !== host) return false;
      if (result.length > 0) { this.error = result; this.domainStatus = ''; this.checkedHost = ''; return false; }
      this.checkedHost = host;
      this.domainStatus = this.port.isControlled() ? 'Available for this local site' : 'Availability confirmed';
      return true;
    } catch (error) { this.error = (error as Error).message; this.checkedHost = ''; this.domainStatus = ''; return false; }
    finally { if (request === this.domainRequest) this.checkingDomain = false; }
  }
  private async create(): Promise<void> {
    if (this.creating) return;
    if (this.newSiteName.trim().length === 0) { this.error = 'Enter a site name'; return; }
    if (this.checkedHost !== this.domain.trim().toLowerCase()) {
      const available: boolean = await this.checkDomain();
      if (!available) return;
    }
    this.creating = true; this.error = '';
    try {
      const ok: boolean = await this.onCreateSite(this.newSiteName.trim(), this.domain.trim().toLowerCase(), this.design, this.purpose);
      if (ok) this.view = 'home';
      else this.error = 'Site creation is unavailable or did not complete. Your choices are preserved.';
    } catch (error) { this.error = (error as Error).message; }
    finally { this.creating = false; }
  }

  @Builder private action(label: string, key: string) {
    Button(label).width('48%').height(56).margin({ bottom: 8 }).backgroundColor('#F1F5F9').fontColor('#16335D')
      .onClick((): void => { this.onFeature(key); });
  }
  @Builder private legacyAction(label: string, section: string) {
    Button(label).width('48%').height(56).margin({ bottom: 8 }).backgroundColor('#F1F5F9').fontColor('#16335D')
      .onClick((): void => { this.onLegacy(section); });
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Row() {
          if (this.view !== 'home') Button('‹ Back').backgroundColor('#FFFFFF').fontColor('#2463A6').onClick((): void => this.back());
          Text(this.view === 'home' ? 'My Site' : this.view === 'create' ? 'Create a site' : this.view === 'themes' ? 'Themes' : 'Navigation menus')
            .fontSize(26).fontWeight(FontWeight.Bold).fontColor('#142A45').layoutWeight(1);
        }.width('100%');
        if (this.error.length > 0) Text(this.error).fontColor('#A42D34').width('100%');
        if (this.port.state().error !== null) Text(this.port.state().error as string).fontColor('#A42D34').width('100%');
        if (this.view === 'home') {
          if (this.siteName.length === 0) {
            Text('Your site starts here').fontSize(21).fontWeight(FontWeight.Medium);
            Text('Create a site to publish posts, manage pages, and see your visitors.').fontColor('#596A7B');
            Button('Create site').onClick((): void => { this.view = 'create'; this.step = 0; });
            Button('Add an existing site').backgroundColor('#E8F0FA').fontColor('#245B99').onClick((): void => this.onLegacy('sites'));
          } else {
            Column({ space: 5 }) {
              Text(this.siteName).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#142A45');
              Text(this.siteHost).fontColor('#5D7285');
              if (this.document().design !== undefined && this.document().design !== '') Text((this.document().design as string) + ' · ' + (this.document().purpose as string)).fontColor('#5D7285');
              Button('Switch site').backgroundColor('#E8F0FA').fontColor('#245B99').onClick((): void => this.onLegacy('sites'));
            }.padding(18).backgroundColor('#EAF3FB').borderRadius(16).width('100%');
            Text('Create and manage').fontSize(18).fontWeight(FontWeight.Medium).width('100%');
            Column({ space: 6 }) {
              Text('At a glance').fontSize(18).fontWeight(FontWeight.Medium);
              Text(this.dashboardSummary.length > 0 ? this.dashboardSummary : 'Your recent activity will appear here.').fontColor('#596A7B');
              Text('Theme · ' + (this.document().activeTheme || 'Unavailable') + '  •  ' + String(this.document().menus.length) + ' menus').fontColor('#527192');
            }.padding(16).backgroundColor('#F1F5F9').borderRadius(14).width('100%');
            Row({ space: 8 }) { this.action('New post', 'posts'); this.legacyAction('Pages', 'pages'); }.width('100%');
            Row({ space: 8 }) { this.action('Media', 'media'); this.action('Comments', 'comments'); }.width('100%');
            Row({ space: 8 }) { this.legacyAction('Stats', 'stats'); this.legacyAction('Domains', 'domains'); }.width('100%');
            Row({ space: 8 }) { this.action('Notifications', 'notifications'); this.legacyAction('Support', 'support'); }.width('100%');
            Text('Site tools').fontSize(18).fontWeight(FontWeight.Medium).width('100%');
            Row({ space: 8 }) {
              Button('Themes').width('48%').onClick((): void => { this.view = 'themes'; void this.port.retry(); });
              Button('Menus').width('48%').onClick((): void => { this.view = 'menus'; void this.port.retry(); });
            }.width('100%');
            Row({ space: 8 }) { this.action('People & settings', 'admin'); this.action('Jetpack', 'jetpack'); }.width('100%');
            Button('Create another site').backgroundColor('#E8F0FA').fontColor('#245B99').onClick((): void => { this.view = 'create'; this.step = 0; });
          }
        } else if (this.view === 'create') {
          Text('Step ' + String(this.step + 1) + ' of 3').fontColor('#527192').width('100%');
          if (this.step === 0) {
            Text('What is your site for?').fontSize(19).width('100%');
            Row({ space: 8 }) {
              Button('Personal').backgroundColor(this.purpose === 'Personal' ? '#2463A6' : '#E8F0FA').onClick((): void => { this.purpose = 'Personal'; });
              Button('Business').backgroundColor(this.purpose === 'Business' ? '#2463A6' : '#E8F0FA').onClick((): void => { this.purpose = 'Business'; });
            }
            TextInput({ placeholder: 'Site name', text: this.newSiteName }).onChange((value: string): void => { this.newSiteName = value; this.error = ''; });
            Button('Continue').onClick((): void => { if (this.newSiteName.trim().length === 0) this.error = 'Enter a site name'; else { this.error = ''; this.step = 1; } });
          } else if (this.step === 1) {
            Text('Choose a design').fontSize(19).width('100%');
            Row({ space: 8 }) {
              Button('Classic').backgroundColor(this.design === 'Classic' ? '#2463A6' : '#E8F0FA').onClick((): void => { this.design = 'Classic'; });
              Button('Magazine').backgroundColor(this.design === 'Magazine' ? '#2463A6' : '#E8F0FA').onClick((): void => { this.design = 'Magazine'; });
            }
            Text('Preview: ' + this.design + ' · ' + this.newSiteName).padding(20).backgroundColor('#EAF3FB').width('100%');
            Button('Continue').onClick((): void => { this.step = 2; });
          } else {
            Text('Choose a domain').fontSize(19).width('100%');
            TextInput({ placeholder: 'example.wordpress.com', text: this.domain }).onChange((value: string): void => { this.domain = value; this.error = ''; this.domainStatus = ''; this.checkedHost = ''; this.domainRequest += 1; this.checkingDomain = false; });
            Text('Controlled local mode creates a local site. Domain availability and paid plans require a connected service.').fontColor('#596A7B');
            Button(this.checkingDomain ? 'Checking…' : 'Check domain').enabled(!this.checkingDomain && !this.creating).onClick((): void => { void this.checkDomain(); });
            if (this.domainStatus.length > 0) Text(this.domainStatus).fontColor('#2463A6');
            Button(this.creating ? 'Creating…' : 'Create site').enabled(!this.creating).onClick((): void => { void this.create(); });
          }
        } else if (this.view === 'themes') {
          if (this.port.isControlled()) Text('Local preview themes').fontColor('#527192').width('100%');
          Text('Current theme: ' + (this.document().activeTheme || 'Not available')).fontSize(17).width('100%');
          TextInput({ placeholder: 'Search themes', text: this.query }).onChange((value: string): void => { this.query = value; });
          if (this.port.state().load.phase === 'loading') Text('Loading themes…');
          if (this.document().themes.length === 0) Text('No themes are available for this site.').fontColor('#596A7B');
          ForEach(this.document().themes.filter((theme: FullTheme): boolean => theme.name.toLowerCase().includes(this.query.toLowerCase())), (theme: FullTheme) => {
            Column({ space: 5 }) {
              Text(theme.name + (theme.id === this.document().activeTheme ? ' · Current' : '')).fontSize(18).fontWeight(FontWeight.Medium);
              Text(theme.description).fontColor('#596A7B');
              Button('Preview').onClick((): void => { this.selectedTheme = theme.id; });
              if (this.selectedTheme === theme.id) {
                if (theme.preview.length > 0) Image(theme.preview).width('100%').height(160).objectFit(ImageFit.Cover);
                else Column({ space: 8 }) {
                  Text(this.siteName || 'Your site').fontSize(19).fontWeight(FontWeight.Bold);
                  Text('A sample article title').fontSize(16);
                  Text('A preview of the ' + theme.name + ' layout').fontColor('#596A7B');
                  Row({ space: 6 }) {
                    Text('Story').padding(8).backgroundColor('#FFFFFF');
                    Text('Photos').padding(8).backgroundColor('#FFFFFF');
                  }
                }.padding(16).backgroundColor(theme.id === 'grid' ? '#E8F0FA' : '#FAF7F0').width('100%');
                Button('Activate').enabled(!this.port.state().busy && this.port.can('activateTheme') && theme.id !== this.document().activeTheme)
                  .onClick((): void => this.confirmTheme(theme.id));
              }
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (theme: FullTheme): string => theme.id);
          Button('Retry').onClick((): void => { void this.port.retry(); });
        } else if (this.view === 'menus') {
          Text('Navigation menus').fontSize(19).width('100%');
          TextInput({ placeholder: 'Menu name', text: this.menuName }).onChange((value: string): void => { this.menuName = value; });
          TextInput({ placeholder: 'Description (optional)', text: this.menuDescription }).onChange((value: string): void => { this.menuDescription = value; });
          TextInput({ placeholder: 'Location (optional)', text: this.menuLocation }).onChange((value: string): void => { this.menuLocation = value; });
          Button('Create menu').enabled(!this.port.state().busy && this.port.can('replace')).onClick((): void => {
            if (this.menuName.trim().length === 0) { this.error = 'Enter a menu name'; return; }
            void this.port.createMenu(this.menuName, this.menuDescription, this.menuLocation).then((ok: boolean): void => {
              if (ok) { this.menuName = ''; this.menuDescription = ''; this.menuLocation = ''; this.error = ''; }
            });
          });
          if (this.document().menus.length === 0) Text('No menus yet. Create one above.').fontColor('#596A7B');
          ForEach(this.document().menus, (menu: FullMenu) => {
            Column({ space: 6 }) {
              Text(menu.name + (menu.location.length > 0 ? ' · ' + menu.location : '')).fontSize(18).fontWeight(FontWeight.Medium);
              Text(menu.description).fontColor('#596A7B');
              Row({ space: 8 }) {
                Button('Edit items').onClick((): void => { this.menuId = menu.id; this.view = 'menuDetail'; });
                Button('Delete').backgroundColor('#FFF1F0').fontColor('#A42D34').onClick((): void => this.confirmDeleteMenu(menu.id, menu.name));
              }
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (menu: FullMenu): string => menu.id);
        } else if (this.view === 'menuDetail') {
          if (this.selectedMenu() !== null) {
            Text((this.selectedMenu() as FullMenu).name).fontSize(21).fontWeight(FontWeight.Medium).width('100%');
            TextInput({ placeholder: 'Item title', text: this.itemTitle }).onChange((value: string): void => { this.itemTitle = value; });
            TextInput({ placeholder: 'Page or URL', text: this.itemTarget }).onChange((value: string): void => { this.itemTarget = value; });
            TextInput({ placeholder: 'Parent item ID (optional)', text: this.itemParent }).onChange((value: string): void => { this.itemParent = value; });
            Button('Add item').enabled(!this.port.state().busy && this.port.can('replace') && this.editingItem === '').onClick((): void => {
              if (this.itemTitle.trim().length === 0 || this.itemTarget.trim().length === 0) { this.error = 'Enter a title and target'; return; }
              void this.port.addItem(this.menuId, this.itemTitle, this.itemTarget, this.itemParent).then((ok: boolean): void => {
                if (ok) { this.itemTitle = ''; this.itemTarget = ''; this.itemParent = ''; this.error = ''; }
              });
            });
            ForEach((this.selectedMenu() as FullMenu).items, (item: FullMenuItem) => {
              Column({ space: 5 }) {
                Text(item.title + ' → ' + item.target).fontSize(16);
                Row({ space: 8 }) {
                  Button('Edit').onClick((): void => { this.editingItem = item.id; this.itemTitle = item.title; this.itemTarget = item.target; this.itemParent = item.parentId; });
                  Button('↑').onClick((): void => { void this.port.moveItem(this.menuId, item.id, -1); });
                  Button('↓').onClick((): void => { void this.port.moveItem(this.menuId, item.id, 1); });
                  Button('Delete').backgroundColor('#FFF1F0').fontColor('#A42D34').onClick((): void => this.confirmDeleteItem(this.menuId, item));
                }
                if (this.editingItem === item.id) {
                  TextInput({ placeholder: 'Title', text: this.itemTitle }).onChange((value: string): void => { this.itemTitle = value; });
                  TextInput({ placeholder: 'Target', text: this.itemTarget }).onChange((value: string): void => { this.itemTarget = value; });
                  TextInput({ placeholder: 'Parent item ID', text: this.itemParent }).onChange((value: string): void => { this.itemParent = value; });
                  Row({ space: 8 }) {
                    Button('Cancel').onClick((): void => { this.editingItem = ''; });
                    Button('Save').enabled(!this.port.state().busy).onClick((): void => {
                      void this.port.updateItem(this.menuId, item.id, this.itemTitle, this.itemTarget, this.itemParent).then((ok: boolean): void => { if (ok) this.editingItem = ''; });
                    });
                  }
                }
              }.padding(12).backgroundColor('#F1F5F9').borderRadius(10).width('100%');
            }, (item: FullMenuItem): string => item.id);
          }
        }
      }.padding(18).width('100%');
    }.width('100%').height('100%').backgroundColor('#FFFFFF');
  }
}

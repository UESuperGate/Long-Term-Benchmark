import { MigrationController } from '../core/MigrationController';
import { SiteRecord } from '../core/MigrationContract';

@Component
export struct FullShell {
  controller!: MigrationController;
  revision: number = 0;
  initialTab: string = 'mysite';
  modeLabel: string = '';
  connectedName: string = '';
  onConnected: (key: string) => void = (key: string): void => {};
  onTabChanged: (key: string) => void = (key: string): void => {};
  onOpenFeature: (key: string, params: string) => void = (key: string, params: string): void => {};
  onOpenLegacy: (section: string) => void = (section: string): void => {};
  onOpenReader: () => void = (): void => {};
  onOpenAccount: () => void = (): void => {};
  onOpenHelp: () => void = (): void => {};
  onAddSite: () => void = (): void => {};
  onScopeChanged: () => void = (): void => {};
  @State private tab: string = 'mysite';
  aboutToAppear(): void { this.tab = this.initialTab; }
  private title(): string {
    if (this.tab === 'reader') return 'Reader';
    if (this.tab === 'notifications') return 'Notifications';
    if (this.tab === 'me') return 'Me';
    return 'My Site';
  }
  private selectedSite(): SiteRecord | null {
    const state = this.controller.state();
    if (state.selected === null || state.sites.data === null) return null;
    for (const site of state.sites.data) if (site.localId === state.selected.localId) return site;
    return null;
  }
  private selectTab(key: string): void {
    this.tab = key;
    this.onTabChanged(key);
    if (key === 'reader') this.onOpenFeature('reader', '');
    if (key === 'notifications') this.onOpenFeature('notifications', '');
  }
  @Builder private siteHeader() {
    Row({ space: 12 }) {
      Column({ space: 4 }) {
        Text(this.selectedSite()?.name || 'Choose a site').fontSize(20).fontWeight(FontWeight.Bold)
          .maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
        Text(this.selectedSite()?.host || 'Your sites and tools').fontSize(13).fontColor('#596a7b')
          .maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Button('Switch').id('full-site-picker').height(44).onClick(() => this.onOpenLegacy('sites'))
    }.width('100%').padding(14).backgroundColor('#eef4fa').borderRadius(12)
  }
  @Builder private navigationCard(title: string) {
    Text(title).fontSize(17).fontWeight(FontWeight.Medium).width('100%')
  }
  build() {
    Column({ space: 0 }) {
      Row({ space: 12 }) {
        Text(this.title()).fontSize(27).fontWeight(FontWeight.Bold).layoutWeight(1)
        Button('Help').id('full-help').height(44).onClick(() => this.onOpenHelp())
      }.width('100%').padding({left:18,right:18,top:20,bottom:12})
      if (this.modeLabel.length > 0) {
        Text(this.modeLabel).id('full-mode-label').fontSize(12).fontColor('#245b99')
          .width('100%').padding({left:18,right:18,bottom:8})
      }
      Scroll() {
        Column({ space: 18 }) {
          if (this.tab === 'mysite') {
            if (this.connectedName.length > 0) {
              Column({ space: 10 }) {
                this.navigationCard('Connected site · ' + this.connectedName)
                Row({ space: 6 }) {
                  Button('Posts').layoutWeight(1).onClick(() => this.onConnected('posts'))
                  Button('Media').layoutWeight(1).onClick(() => this.onConnected('media'))
                  Button('Comments').layoutWeight(1).onClick(() => this.onConnected('comments'))
                }.width('100%')
                Button('Manage connected site').width('100%').onClick(() => this.onConnected('dashboard'))
              }.width('100%').padding(16).backgroundColor('#eaf4fc').borderRadius(12)
            }
            this.siteHeader()
            if (this.controller.state().selected === null) {
              Column({ space: 10 }) {
                Text('Start with a site').fontSize(20).fontWeight(FontWeight.Medium)
                Text('Create a local site or connect an existing site to see its content and tools.')
                  .fontColor('#596a7b')
                Button('Create a site').id('full-create-site').height(48).width('100%')
                  .onClick(() => this.onOpenFeature('mysite', 'create'))
                Button('Add an existing site').id('full-add-site').height(48).width('100%')
                  .onClick(() => this.onAddSite())
              }.width('100%').padding(18).backgroundColor('#f5f7fa').borderRadius(12)
            } else {
              Column({ space: 10 }) {
                this.navigationCard('Create and manage')
                Row({ space: 10 }) {
                  Button('Posts').id('full-posts').layoutWeight(1).height(54)
                    .onClick(() => this.onOpenFeature('posts', ''))
                  Button('Media').id('full-media').layoutWeight(1).height(54)
                    .onClick(() => this.onOpenFeature('media', ''))
                }.width('100%')
                Row({ space: 10 }) {
                  Button('Pages').id('full-pages').layoutWeight(1).height(54)
                    .onClick(() => this.onOpenLegacy('pages'))
                  Button('Comments').id('full-comments').layoutWeight(1).height(54)
                    .onClick(() => this.onOpenFeature('comments', ''))
                }.width('100%')
                Button('My Site dashboard').id('full-mysite').height(48).width('100%')
                  .onClick(() => this.onOpenFeature('mysite', ''))
              }.width('100%').padding(16).backgroundColor('#f5f7fa').borderRadius(12)
              Column({ space: 10 }) {
                this.navigationCard('Site and account')
                Row({ space: 10 }) {
                  Button('Stats').id('full-stats').layoutWeight(1).height(50)
                    .onClick(() => this.onOpenLegacy('stats'))
                  Button('Domains').id('full-domains').layoutWeight(1).height(50)
                    .onClick(() => this.onOpenLegacy('domains'))
                }.width('100%')
                Row({ space: 10 }) {
                  Button('Settings & people').id('full-admin').layoutWeight(1).height(50)
                    .onClick(() => this.onOpenFeature('admin', ''))
                  Button('Jetpack').id('full-jetpack').layoutWeight(1).height(50)
                    .onClick(() => this.onOpenFeature('jetpack', ''))
                }.width('100%')
                Button('Support').id('full-support').height(48).width('100%')
                  .onClick(() => this.onOpenLegacy('support'))
              }.width('100%').padding(16).backgroundColor('#f5f7fa').borderRadius(12)
            }
          } else if (this.tab === 'reader') {
            Column({ space: 12 }) {
              Text('Discover and save stories').fontSize(20).fontWeight(FontWeight.Medium)
              Button('Reader tools').id('full-reader-tools').height(50).width('100%')
                .onClick(() => this.onOpenFeature('reader', ''))
              Button('WordPress Reader').id('full-reader-open').height(50).width('100%')
                .onClick(() => this.onOpenReader())
            }.width('100%').padding(18).backgroundColor('#f5f7fa').borderRadius(12)
          } else if (this.tab === 'notifications') {
            Column({ space: 12 }) {
              Text('Activity and reminders').fontSize(20).fontWeight(FontWeight.Medium)
              Button('Open notifications').id('full-notifications-open').height(50).width('100%')
                .onClick(() => this.onOpenFeature('notifications', ''))
            }.width('100%').padding(18).backgroundColor('#f5f7fa').borderRadius(12)
          } else {
            Column({ space: 12 }) {
              Text('Your account').fontSize(20).fontWeight(FontWeight.Medium)
              Button('WordPress.com account').id('full-account').height(50).width('100%')
                .onClick(() => this.onOpenAccount())
              Button('Help and support').id('full-me-support').height(50).width('100%')
                .onClick(() => this.onOpenLegacy('support'))
              Button('App settings').id('full-me-settings').height(50).width('100%')
                .onClick(() => this.onOpenFeature('admin', 'app'))
              Button('Add site').id('full-me-add-site').height(50).width('100%')
                .onClick(() => this.onAddSite())
            }.width('100%').padding(18).backgroundColor('#f5f7fa').borderRadius(12)
          }
        }.width('100%').padding({left:16,right:16,bottom:24}).alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).width('100%')
      Row({ space: 4 }) {
        Button('My Site').id('full-tab-mysite').layoutWeight(1).height(52)
          .backgroundColor(this.tab === 'mysite' ? '#1769aa' : '#e8edf2')
          .fontColor(this.tab === 'mysite' ? '#ffffff' : '#24465e')
          .onClick(() => this.selectTab('mysite'))
        Button('Reader').id('full-tab-reader').layoutWeight(1).height(52)
          .backgroundColor(this.tab === 'reader' ? '#1769aa' : '#e8edf2')
          .fontColor(this.tab === 'reader' ? '#ffffff' : '#24465e')
          .onClick(() => this.selectTab('reader'))
        Button('Notifications').id('full-tab-notifications').layoutWeight(1).height(52)
          .backgroundColor(this.tab === 'notifications' ? '#1769aa' : '#e8edf2')
          .fontColor(this.tab === 'notifications' ? '#ffffff' : '#24465e')
          .onClick(() => this.selectTab('notifications'))
        Button('Me').id('full-tab-me').layoutWeight(1).height(52)
          .backgroundColor(this.tab === 'me' ? '#1769aa' : '#e8edf2')
          .fontColor(this.tab === 'me' ? '#ffffff' : '#24465e')
          .onClick(() => this.selectTab('me'))
      }.width('100%').padding(8).backgroundColor('#ffffff')
    }.width('100%').height('100%').backgroundColor('#ffffff')
  }
}

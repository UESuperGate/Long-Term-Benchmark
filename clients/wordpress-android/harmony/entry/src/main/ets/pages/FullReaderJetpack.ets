import { scanBarcode, scanCore } from '@kit.ScanKit';
import { FullReaderPort, FullReaderDocument, FullControlledArticle, FullJetpackPort, FullJetpackDocument, FullJetpackBackup, FullScan, FullConnection, FullCampaign, FullQrRequest } from '../core/FullReaderJetpack';

@Component
export struct FullReaderTools {
  port!: FullReaderPort;
  @Prop @Watch('resetForScope') scopeKey: string = '';
  onOpenReader: () => void = (): void => {};
  @State private revision: number = 0;
  @State private tag: string = '';
  @State private source: string = '';
  @State private postId: string = '';
  @State private reason: string = '';
  @State private note: string = '';
  @State private confirm: string = '';
  @State private error: string = '';
  @State private category: string = 'Discover';
  @State private search: string = '';
  @State private selectedArticle: string = '';
  @State private title: string = '';
  @State private author: string = '';
  @State private articleSource: string = '';
  @State private body: string = '';
  @State private commentBody: string = '';
  aboutToAppear(): void { this.port.onChanged = (): void => { this.revision += 1; }; }
  aboutToDisappear(): void { this.port.onChanged = null; }
  private resetForScope(): void {
    this.tag = ''; this.source = ''; this.postId = ''; this.reason = ''; this.note = '';
    this.confirm = ''; this.error = ''; this.category = 'Discover'; this.search = '';
    this.selectedArticle = ''; this.title = ''; this.author = ''; this.articleSource = '';
    this.body = ''; this.commentBody = '';
  }
  private document(): FullReaderDocument { return this.port.document(); }
  private articles(): FullControlledArticle[] {
    const results: FullControlledArticle[] = [];
    for (let article of this.document().articles) {
      if (this.category === 'Saved' && !article.saved) continue;
      if (this.category === 'Likes' && !article.liked) continue;
      if (this.category === 'Following' && !this.document().tags.includes(article.source.toLowerCase())) continue;
      if (this.document().muted.includes(article.source)) continue;
      if (this.search.length > 0 && !article.title.toLowerCase().includes(this.search.toLowerCase()) &&
        !article.body.toLowerCase().includes(this.search.toLowerCase())) continue;
      results.push(article);
    }
    return results;
  }
  private report(): void {
    AlertDialog.show({ title: 'Report this post?', message: this.postId,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Report', action: (): void => { void this.port.reportPost(this.postId, this.reason); } } });
  }
  private mute(): void {
    AlertDialog.show({ title: 'Mute this source?', message: this.source,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Mute', action: (): void => { void this.port.muteSource(this.source); } } });
  }
  build() {
    Scroll() {
      Column({ space: 14 }) {
        Text('Reader tools').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#142A45').width('100%');
        Text('Discover, Following, Saved, Likes, search, post details, comments, and bookmarks live in the Reader.').fontColor('#596A7B').width('100%');
        Button('Open Reader').onClick((): void => this.onOpenReader());
        if (this.port.isControlled()) {
          Text('Controlled local reading list').fontSize(19).fontWeight(FontWeight.Medium).width('100%');
          Text('Add an article you want to keep on this device.').fontColor('#596A7B').width('100%');
          TextInput({ placeholder: 'Title', text: this.title }).onChange((value: string): void => { this.title = value; });
          TextInput({ placeholder: 'Author', text: this.author }).onChange((value: string): void => { this.author = value; });
          TextInput({ placeholder: 'Source or tag', text: this.articleSource }).onChange((value: string): void => { this.articleSource = value; });
          TextArea({ placeholder: 'Article text', text: this.body }).height(120).onChange((value: string): void => { this.body = value; });
          Button('Add to local Reader').enabled(!this.port.state().busy && this.port.can('replace')).onClick((): void => {
            if (this.title.trim().length === 0 || this.body.trim().length === 0) { this.error = 'Enter a title and article text'; return; }
            this.error = '';
            void this.port.addArticle(this.title, this.author, this.articleSource, this.body).then((ok: boolean): void => {
              if (ok) { this.title = ''; this.author = ''; this.articleSource = ''; this.body = ''; }
            });
          });
          Row({ space: 6 }) {
            ForEach(['Discover', 'Following', 'Saved', 'Likes'], (kind: string) => {
              Button(kind).fontSize(12).backgroundColor(this.category === kind ? '#2463A6' : '#E8F0FA')
                .onClick((): void => { this.category = kind; this.selectedArticle = ''; });
            }, (kind: string): string => kind);
          }.width('100%');
          TextInput({ placeholder: 'Search local articles', text: this.search }).onChange((value: string): void => { this.search = value; });
          if (this.articles().length === 0) Text('No articles in ' + this.category.toLowerCase() + '.').fontColor('#596A7B');
          ForEach(this.articles(), (article: FullControlledArticle) => {
            Column({ space: 6 }) {
              Text(article.title).fontSize(18).fontWeight(FontWeight.Medium);
              Text(article.author + ' · ' + article.source).fontColor('#596A7B');
              Text((article.liked ? '1' : '0') + ' local likes').fontColor('#527192');
              Row({ space: 8 }) {
                Button('Read').onClick((): void => { this.selectedArticle = article.id; this.postId = article.id; this.source = article.source; });
                Button(article.saved ? 'Saved' : 'Save').enabled(!this.port.state().busy && this.port.can('replace'))
                  .onClick((): void => { void this.port.saved(article.id, !article.saved); });
                Button(article.liked ? 'Liked' : 'Like').enabled(!this.port.state().busy && this.port.can('replace'))
                  .onClick((): void => { void this.port.liked(article.id, !article.liked); });
              }
              if (this.selectedArticle === article.id) {
                Text(article.body).width('100%');
                Text(String(article.comments.length) + ' comments').fontColor('#596A7B');
                ForEach(article.comments, (comment: string) => { Text(comment).padding(8).backgroundColor('#FFFFFF').width('100%'); }, (comment: string, index: number): string => article.id + ':' + String(index));
                TextArea({ placeholder: 'Write a comment', text: this.commentBody }).height(76).onChange((value: string): void => { this.commentBody = value; });
                Button('Post comment').enabled(!this.port.state().busy && this.port.can('replace') && this.commentBody.trim().length > 0).onClick((): void => {
                  void this.port.comment(article.id, this.commentBody).then((ok: boolean): void => { if (ok) this.commentBody = ''; });
                });
              }
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (article: FullControlledArticle): string => article.id);
          if (this.document().tags.length > 0) Text('Followed tags: ' + this.document().tags.join(', ')).fontColor('#596A7B').width('100%');
        }
        if (this.port.state().error !== null) Text(this.port.state().error as string).fontColor('#A42D34');
        if (this.error.length > 0) Text(this.error).fontColor('#A42D34');
        Text('Follow a tag').fontSize(19).fontWeight(FontWeight.Medium).width('100%');
        TextInput({ placeholder: 'Tag', text: this.tag }).onChange((value: string): void => { this.tag = value; });
        Row({ space: 8 }) {
          Button('Follow').enabled(!this.port.state().busy && this.port.can('followTag')).onClick((): void => { void this.port.followTag(this.tag, true); });
          Button('Unfollow').enabled(!this.port.state().busy && this.port.can('unfollowTag')).onClick((): void => { void this.port.followTag(this.tag, false); });
        }
        Text('Post actions').fontSize(19).fontWeight(FontWeight.Medium).width('100%');
        TextInput({ placeholder: 'Post ID', text: this.postId }).onChange((value: string): void => { this.postId = value; });
        TextArea({ placeholder: 'Reblog note', text: this.note }).height(76).onChange((value: string): void => { this.note = value; });
        Button(this.port.isControlled() ? 'Reblog to local site' : 'Reblog to selected site').enabled(!this.port.state().busy && this.port.can('reblog')).onClick((): void => { void this.port.reblog(this.postId, this.note); });
        TextInput({ placeholder: 'Report reason', text: this.reason }).onChange((value: string): void => { this.reason = value; });
        Button('Report post').enabled(!this.port.state().busy && this.port.can('reportPost') && this.postId.length > 0 && this.reason.length > 0).backgroundColor('#FFF1F0').fontColor('#A42D34')
          .onClick((): void => this.report());
        TextInput({ placeholder: 'Source site', text: this.source }).onChange((value: string): void => { this.source = value; });
        Button('Mute source').enabled(!this.port.state().busy && this.port.can('muteSource') && this.source.length > 0).backgroundColor('#FFF1F0').fontColor('#A42D34')
          .onClick((): void => this.mute());
        if (this.port.isControlled() && this.document().muted.length > 0) Text('Muted: ' + this.document().muted.join(', ')).fontColor('#596A7B').width('100%');
        if (this.port.isControlled() && this.document().reports.length > 0) Text('Local reports: ' + this.document().reports.join('; ')).fontColor('#596A7B').width('100%');
        if (this.port.isControlled() && this.document().reblogs.length > 0) Text('Local reblogs: ' + this.document().reblogs.join('; ')).fontColor('#596A7B').width('100%');
      }.padding(18).width('100%');
    }.width('100%').height('100%').backgroundColor('#FFFFFF');
  }
}

@Component
export struct FullJetpack {
  port!: FullJetpackPort;
  @Prop @Watch('resetForScope') scopeKey: string = '';
  @State private revision: number = 0;
  @State private tab: string = 'Backup';
  @State private service: string = '';
  @State private postId: string = '';
  @State private goal: string = 'Visitors';
  @State private budget: string = '';
  @State private days: string = '7';
  @State private qrCode: string = '';
  @State private scanning: boolean = false;
  @State private inspectedCode: string = '';
  @State private error: string = '';
  aboutToAppear(): void { this.port.onChanged = (): void => { this.revision += 1; }; }
  aboutToDisappear(): void { this.port.onChanged = null; }
  private resetForScope(): void {
    this.tab = 'Backup'; this.service = ''; this.postId = ''; this.goal = 'Visitors';
    this.budget = ''; this.days = '7'; this.qrCode = ''; this.inspectedCode = ''; this.error = '';
  }
  private document(): FullJetpackDocument { return this.port.document(); }
  private confirmRestore(backup: FullJetpackBackup): void {
    AlertDialog.show({ title: 'Restore backup?', message: backup.date + (this.port.isControlled() ?
      '\nReplace the local social connection list with this snapshot.' : ''),
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Restore', action: (): void => { void this.port.restore(backup.id); } } });
  }
  private confirmDisconnect(connection: FullConnection): void {
    AlertDialog.show({ title: 'Disconnect account?', message: connection.service + ' · ' + connection.account,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Disconnect', action: (): void => { void this.port.disconnect(connection.id); } } });
  }
  private confirmBlaze(): void {
    AlertDialog.show({ title: 'Create promotion?', message: this.goal + ' · ' + this.budget + ' for ' + this.days + ' days. Payment and publication require service confirmation.',
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Continue', action: (): void => { void this.port.blaze(this.postId, this.goal, this.budget, Number(this.days)); } } });
  }
  private confirmQr(request: FullQrRequest): void {
    AlertDialog.show({ title: 'Authorize login?', message: request.device + ' · ' + request.location,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Confirm', action: (): void => { void this.port.confirmQr(request.id); } } });
  }
  private async scanRequest(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context || this.scanning || !this.port.can('inspectQr')) return;
    const key = this.scopeKey;
    this.scanning = true;
    this.error = '';
    this.inspectedCode = '';
    this.qrCode = '';
    try {
      const result = await scanBarcode.startScanForResult(context, {
        scanTypes: [scanCore.ScanType.QR_CODE], enableAlbum: false
      });
      if (key !== this.scopeKey) return;
      // Only an opaque request reference is accepted. Never open a scanned URL.
      if (!/^[A-Za-z0-9_-]{6,256}$/.test(result.originalValue)) {
        this.error = 'Invalid login request. Scan a new request code.';
        return;
      }
      this.qrCode = result.originalValue;
      await this.inspectQr();
    } catch (error) {
      if (key === this.scopeKey) this.error = 'Scan cancelled or unavailable. Retry or enter the request code.';
    } finally { this.scanning = false; }
  }
  private async inspectQr(): Promise<void> {
    this.inspectedCode = '';
    const code: string = this.qrCode.trim();
    const ok: boolean = await this.port.inspectQr(code);
    if (ok && this.qrCode.trim() === code) this.inspectedCode = code;
  }
  @Builder private tabButton(name: string) {
    Button(name).fontSize(13).backgroundColor(this.tab === name ? '#2463A6' : '#E8F0FA')
      .fontColor(this.tab === name ? '#FFFFFF' : '#245B99').onClick((): void => { this.tab = name; this.error = ''; });
  }
  build() {
    Scroll() {
      Column({ space: 13 }) {
        Text('Jetpack').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#142A45').width('100%');
        if (this.port.isControlled()) Text('Controlled local preview · scans, restores, connections, and promotions do not affect an external site').fontColor('#527192').width('100%');
        Row({ space: 6 }) { this.tabButton('Backup'); this.tabButton('Scan'); this.tabButton('Social'); }.width('100%');
        Row({ space: 6 }) { this.tabButton('Blaze'); this.tabButton('QR login'); }.width('100%');
        if (this.port.state().load.phase === 'loading') Text('Loading…').fontColor('#596A7B');
        if (this.port.state().error !== null) Text(this.port.state().error as string).fontColor('#A42D34');
        if (this.error.length > 0) Text(this.error).fontColor('#A42D34');
        Button('Refresh').backgroundColor('#E8F0FA').fontColor('#245B99').onClick((): void => { void this.port.retry(); });
        if (this.tab === 'Backup') {
          Text('Backup history').fontSize(19).fontWeight(FontWeight.Medium).width('100%');
          if (this.port.isControlled()) Button('Back up local connections')
            .enabled(!this.port.state().busy && this.port.can('backup')).onClick(() => { void this.port.remote('backup', '{}'); })
          if (this.document().backups.length === 0) Text('No backups are available.').fontColor('#596A7B');
          ForEach(this.document().backups, (backup: FullJetpackBackup) => {
            Column({ space: 5 }) {
              Text(backup.date + ' · ' + backup.status).fontSize(17).fontWeight(FontWeight.Medium);
              Text(String(backup.progress) + '%').fontColor('#596A7B');
              Button('Restore').enabled(!this.port.state().busy && this.port.can('restore') && backup.status === 'Ready').onClick((): void => this.confirmRestore(backup));
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (backup: FullJetpackBackup): string => backup.id);
        } else if (this.tab === 'Scan') {
          if (this.port.state().busy) LoadingProgress().width(28).height(28)
          Button(this.port.isControlled() ? 'Check local plugin settings' : 'Start security scan').enabled(!this.port.state().busy && this.port.can('scan')).onClick((): void => { void this.port.scan(); });
          if (this.document().scans.length === 0) Text('No scan results yet.').fontColor('#596A7B');
          ForEach(this.document().scans, (scan: FullScan) => {
            Column({ space: 5 }) {
              Text(scan.date + ' · ' + scan.status).fontSize(17).fontWeight(FontWeight.Medium);
              Text(String(scan.issues) + ' issues · ' + scan.detail).fontColor('#596A7B');
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (scan: FullScan): string => scan.id);
        } else if (this.tab === 'Social') {
          TextInput({ placeholder: 'Service to connect', text: this.service }).onChange((value: string): void => { this.service = value; });
          Button('Connect account').enabled(!this.port.state().busy && this.port.can('connect') && this.service.trim().length > 0).onClick((): void => { void this.port.connect(this.service); });
          if (this.document().connections.length === 0) Text('No social accounts are connected.').fontColor('#596A7B');
          ForEach(this.document().connections, (connection: FullConnection) => {
            Column({ space: 5 }) {
              Text(connection.service + ' · ' + connection.account).fontSize(17).fontWeight(FontWeight.Medium);
              Text(connection.status).fontColor('#596A7B');
              Button('Disconnect').enabled(!this.port.state().busy && this.port.can('disconnect')).backgroundColor('#FFF1F0').fontColor('#A42D34')
                .onClick((): void => this.confirmDisconnect(connection));
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (connection: FullConnection): string => connection.id);
        } else if (this.tab === 'Blaze') {
          Text('Promote a post').fontSize(19).fontWeight(FontWeight.Medium).width('100%');
          TextInput({ placeholder: 'Post ID', text: this.postId }).onChange((value: string): void => { this.postId = value; });
          Select([{ value: 'Visitors' }, { value: 'Engagement' }, { value: 'Followers' }]).value(this.goal)
            .onSelect((index: number, value: string): void => { this.goal = value; });
          TextInput({ placeholder: 'Budget', text: this.budget }).onChange((value: string): void => { this.budget = value; });
          TextInput({ placeholder: 'Days', text: this.days }).onChange((value: string): void => { this.days = value; });
          Text('Preview: ' + this.goal + ' · ' + this.budget + ' · ' + this.days + ' days').padding(14).backgroundColor('#EAF3FB').width('100%');
          Button('Review promotion').enabled(!this.port.state().busy && this.port.can('blaze')).onClick((): void => {
            if (this.postId.trim().length === 0 || Number(this.budget) <= 0 || Number(this.days) <= 0) { this.error = 'Enter a post, budget, and duration'; return; }
            this.error = ''; this.confirmBlaze();
          });
          if (this.document().campaigns.length === 0) Text('No promotions yet.').fontColor('#596A7B');
          ForEach(this.document().campaigns, (campaign: FullCampaign) => {
            Column({ space: 5 }) {
              Text(campaign.postId + ' · ' + campaign.status).fontSize(17).fontWeight(FontWeight.Medium);
              Text(campaign.goal + ' · ' + campaign.budget + ' · ' + campaign.result).fontColor('#596A7B');
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (campaign: FullCampaign): string => campaign.id);
        } else if (this.tab === 'QR login') {
          Text('Inspect a login request before authorizing it.').fontColor('#596A7B').width('100%');
          if (this.port.isControlled()) Text('Use LOCAL-LOGIN for a local test request. It expires after two minutes.').fontColor('#527192').width('100%');
          Button('Scan login request').enabled(!this.scanning && !this.port.state().busy && this.port.can('inspectQr'))
            .onClick((): void => { void this.scanRequest(); })
          TextInput({ placeholder: 'QR request code', text: this.qrCode }).enabled(!this.scanning)
            .onChange((value: string): void => { this.qrCode = value; this.inspectedCode = ''; });
          Button('Inspect request').enabled(!this.port.state().busy && this.port.can('inspectQr') && this.qrCode.trim().length > 0).onClick((): void => { void this.inspectQr(); });
          if (this.inspectedCode.length > 0 && this.document().qrRequest !== null) {
            Text((this.document().qrRequest as FullQrRequest).device + ' · ' + (this.document().qrRequest as FullQrRequest).location)
              .fontSize(17).fontWeight(FontWeight.Medium).width('100%');
            Text((this.document().qrRequest as FullQrRequest).status).fontColor('#596A7B');
            if (!this.port.canConfirmQr(this.document().qrRequest as FullQrRequest)) Text('Request expired or already used. Inspect a new request.').fontColor('#A42D34');
            Button('Confirm login').enabled(!this.port.state().busy && this.port.can('confirmQr') && this.port.canConfirmQr(this.document().qrRequest as FullQrRequest))
              .onClick((): void => this.confirmQr(this.document().qrRequest as FullQrRequest));
          }
        }
      }.padding(18).width('100%');
    }.width('100%').height('100%').backgroundColor('#FFFFFF');
  }
}

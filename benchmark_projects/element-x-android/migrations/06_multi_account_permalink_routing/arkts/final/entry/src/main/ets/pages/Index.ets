import { common } from '@kit.AbilityKit';
import { PermalinkRoutingOwner } from '../benchmark/PermalinkRoutingOwner';

class OtherAccountRowItem {
  userId: string = '';
  label: string = '';
}

/** Screen entry for Element X final (v26.11.0): renders interactive AccountSelect sheet and root actions. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State latestSessionLabel: string = 'none';
  @State routeSummary: string = 'empty';
  @State hasAccountSelect: boolean = false;
  @State linkPillText: string = '';
  @State showRoomSubtitle: boolean = false;
  @State selectedAccountLabel: string = '';
  @State isListExpanded: boolean = true;
  @State continueEnabled: boolean = true;
  @State switchError: string = '';
  @State otherAccounts: OtherAccountRowItem[] = [];

  private owner: PermalinkRoutingOwner | null = null;

  aboutToAppear(): void {
    const owner = new PermalinkRoutingOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'appStarted' };
      owner.dispatch(initialEvent).then(() => {
        this.syncFromOwner('preview');
      });
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  private syncFromOwner(step: string): void {
    if (this.owner === null) {
      return;
    }
    const text = JSON.stringify(this.owner.snapshot());
    AppStorage.setOrCreate('appLiveStep', step);
    AppStorage.setOrCreate('appLiveSummary', text);
    AppStorage.setOrCreate('appUiRevision', (AppStorage.get<number>('appUiRevision') ?? 0) + 1);
    this.parseSummary(text);
  }

  private formatStatus(raw: Object | null | undefined): string {
    if (raw === null || raw === undefined) {
      return '';
    }
    const obj = raw as Record<string, Object | null>;
    const emoji = typeof obj['emoji'] === 'string' ? (obj['emoji'] as string) : '';
    const txt = typeof obj['text'] === 'string' ? (obj['text'] as string) : '';
    return [emoji, txt].filter((s: string) => s.length > 0).join(' ');
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      const latest = snap['latestSessionId'];
      this.latestSessionLabel = typeof latest === 'string' && latest.length > 0 ? latest : 'none';
      const backstack = Array.isArray(snap['backstack']) ? (snap['backstack'] as Record<string, Object | null>[]) : [];
      const parts: string[] = [];
      for (let i = 0; i < backstack.length; i++) {
        const b = backstack[i];
        let seg = String(b['target'] ?? '');
        if (typeof b['sessionId'] === 'string') {
          seg += `(${b['sessionId']})`;
        }
        if (typeof b['roomIdOrAlias'] === 'string') {
          seg += `[${b['roomIdOrAlias']}]`;
        }
        if (typeof b['userId'] === 'string') {
          seg += `[${b['userId']}]`;
        }
        parts.push(seg);
      }
      this.routeSummary = parts.length > 0 ? parts.join(' -> ') : 'empty';

      const acctSel = snap['accountSelect'] as Record<string, Object | null> | null;
      if (acctSel !== null && acctSel !== undefined) {
        this.hasAccountSelect = true;
        this.linkPillText = typeof acctSel['linkPillText'] === 'string' ? (acctSel['linkPillText'] as string) : '';
        this.showRoomSubtitle = acctSel['showRoomSubtitle'] === true;
        this.isListExpanded = acctSel['isAccountListExpanded'] === true;
        this.continueEnabled = acctSel['continueEnabled'] !== false;
        this.switchError = typeof acctSel['switchError'] === 'string' ? (acctSel['switchError'] as string) : '';

        const cur = acctSel['currentAccount'] as Record<string, Object | null> | null;
        if (cur !== null && cur !== undefined) {
          const cid = String(cur['userId'] ?? '');
          const cname = typeof cur['displayName'] === 'string' ? (cur['displayName'] as string) : cid;
          const st = this.formatStatus(cur['displayedStatus']);
          this.selectedAccountLabel = st.length > 0 ? `${cname} (${cid}) · ${st}` : `${cname} (${cid})`;
        } else {
          this.selectedAccountLabel = '';
        }

        const others = Array.isArray(acctSel['otherAccounts'])
          ? (acctSel['otherAccounts'] as Record<string, Object | null>[])
          : [];
        const rows: OtherAccountRowItem[] = [];
        for (let i = 0; i < others.length; i++) {
          const row = others[i];
          const u = row['user'] as Record<string, Object | null>;
          const uid = String(u['userId'] ?? '');
          const dname = typeof u['displayName'] === 'string' ? (u['displayName'] as string) : uid;
          const st = this.formatStatus(u['displayedStatus']);
          const unread = typeof row['unreadCount'] === 'number' ? (row['unreadCount'] as number) : 0;
          const item = new OtherAccountRowItem();
          item.userId = uid;
          item.label = `${dname} (${uid})${st.length > 0 ? ` [${st}]` : ''}${unread > 0 ? ` (${unread})` : ''}`;
          rows.push(item);
        }
        this.otherAccounts = rows;
      } else {
        this.hasAccountSelect = false;
        this.otherAccounts = [];
      }
    } catch (_e) {
    }
  }

  private dispatchUi(event: Record<string, Object>, label: string): void {
    if (this.owner === null) {
      return;
    }
    this.owner.dispatch(event).then(() => {
      this.syncFromOwner(label);
    });
  }

  build() {
    Column({ space: 10 }) {
      Text('Element X permalink routing (v26.11.0)').fontSize(18).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(12).fontColor('#3366CC')
      Row({ space: 8 }) {
        Text(`Active: ${this.latestSessionLabel}`).fontSize(13).layoutWeight(1)
        Button('+ Add account')
          .id('root_add_account')
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openAddAccount' };
            this.dispatchUi(ev, 'ui: openAddAccount');
          })
      }.width('100%')

      Text(`Route: ${this.routeSummary}`)
        .fontSize(12)
        .width('100%')
        .padding(8)
        .backgroundColor('#EEF2F7')

      Scroll() {
        Column({ space: 8 }) {
          if (this.hasAccountSelect) {
            Column({ space: 8 }) {
              if (this.linkPillText.length > 0) {
                Text(`Link: ${this.linkPillText}`)
                  .fontSize(13)
                  .width('100%')
                  .padding(8)
                  .backgroundColor('#DCE8FF')
              }
              if (this.showRoomSubtitle) {
                Text('You have not joined this room with any signed-in account yet.')
                  .fontSize(12)
                  .width('100%')
              }
              if (this.selectedAccountLabel.length > 0) {
                Text(`Selected: ${this.selectedAccountLabel}`).fontSize(13).fontWeight(FontWeight.Medium).width('100%')
              }
              Button(this.isListExpanded ? 'Hide other accounts' : 'Switch account')
                .id('account_select_toggle')
                .width('100%')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'accountSelectToggleExpanded' };
                  this.dispatchUi(ev, 'ui: accountSelectToggleExpanded');
                })

              if (this.isListExpanded) {
                ForEach(this.otherAccounts, (item: OtherAccountRowItem) => {
                  Button(item.label)
                    .id(`account_select_row_${item.userId}`)
                    .width('100%')
                    .onClick(() => {
                      const ev: Record<string, Object> = {
                        'name': 'accountSelectSelectAccount',
                        'sessionId': item.userId,
                      };
                      this.dispatchUi(ev, `ui: accountSelectSelectAccount ${item.userId}`);
                    })
                }, (item: OtherAccountRowItem) => `${item.userId}:${item.label}`)
              }

              if (this.switchError.length > 0) {
                Text(`Error: ${this.switchError}`).fontSize(12).fontColor('#B00020').width('100%')
              }

              Row({ space: 10 }) {
                Button('Cancel')
                  .id('account_select_dismiss')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'accountSelectDismiss' };
                    this.dispatchUi(ev, 'ui: accountSelectDismiss');
                  })
                Button('Continue')
                  .id('account_select_continue')
                  .layoutWeight(1)
                  .enabled(this.continueEnabled)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'accountSelectConfirm' };
                    this.dispatchUi(ev, 'ui: accountSelectConfirm');
                  })
              }.width('100%')
            }.width('100%').padding(12).backgroundColor('#F5F8FF')
          }
        }.width('100%')
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(16)
  }
}

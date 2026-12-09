import { common } from '@kit.AbilityKit';
import { EditingOwner } from '../benchmark/EditingOwner';

class MenuRowItem {
  key: string = '';
  label: string = '';
}

class SectionRowItem {
  id: number = 0;
  label: string = '';
}

class PrefRowItem {
  key: string = '';
  label: string = '';
  visible: boolean = true;
}

/** Screen entry for Wikipedia editing (r/50610 final): interactive UI controls bound to EditingOwner. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State activityName: string = 'none';
  @State hasPage: boolean = false;
  @State pageTitle: string = 'none';
  @State pageTabCount: number = 0;
  @State pageLoading: boolean = false;
  @State sections: SectionRowItem[] = [];

  @State hasPopup: boolean = false;
  @State popupItems: MenuRowItem[] = [];

  @State dialogType: string = '';
  @State dialogTitle: string = '';
  @State dialogMessage: string = '';
  @State dialogPositive: string = '';
  @State dialogNegative: string = '';

  @State choiceConfirmButton: string = 'Continue';
  @State choiceSelected: string = 'visual';
  @State choiceDontShowAgain: boolean = false;
  @State choiceShowsDontShowAgain: boolean = true;

  @State hasEditor: boolean = false;
  @State editorTitle: string = '';
  @State editorSectionId: number = 0;
  @State editorStep: string = '';
  @State wikitextText: string = '';

  @State preferences: PrefRowItem[] = [];
  @State prefsSummary: string = 'editorModeChoice=null · showDialog=null';

  private owner: EditingOwner | null = null;
  private suppressTextSync: boolean = false;

  aboutToAppear(): void {
    const owner = new EditingOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const sec0: Record<string, Object> = { 'id': 0, 'anchor': '' };
      const sec1: Record<string, Object> = { 'id': 1, 'anchor': 'Early_life' };
      const lovelace: Record<string, Object> = {
        'revision': 500,
        'isArticle': true,
        'descriptionEditable': true,
        'sections': [sec0, sec1],
        'wikitext': 'Ada Lovelace was a mathematician.',
        'summaryRevisions': [500, 512]
      };
      const pages: Record<string, Object> = { 'Lovelace': lovelace };
      const server: Record<string, Object> = { 'pages': pages };
      const androidv1: Record<string, Object> = { 'visualEditorEnabled': true };
      const remoteConfig: Record<string, Object> = { 'androidv1': androidv1 };
      const given: Record<string, Object> = {
        'language': 'en',
        'openPage': 'Lovelace',
        'remoteConfig': remoteConfig,
        'server': server
      };
      owner.mount(given);
      this.syncFromOwner('preview');
    } else {
      this.parseSummary(this.summary);
    }
  }

  onSnapshotChanged(): void {
    this.parseSummary(this.summary);
  }

  onBackPress(): boolean {
    const ev: Record<string, Object> = { 'name': 'pressBack' };
    this.dispatchUi(ev, 'ui: pressBack');
    return true;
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

  private mapMenuItem(raw: string): MenuRowItem {
    const row = new MenuRowItem();
    if (raw === 'menu_page_header_edit_description') {
      row.key = 'editDescription';
      row.label = 'Edit description';
    } else if (raw === 'menu_page_header_edit_lead_section') {
      row.key = 'editLeadSection';
      row.label = 'Edit lead section';
    } else {
      row.key = raw;
      row.label = raw;
    }
    return row;
  }

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      this.activityName = typeof snap['activity'] === 'string' ? (snap['activity'] as string) : 'none';

      const ui = this.owner !== null ? this.owner.uiState() : ({} as Record<string, Object | null>);

      // Popup menu
      const popup = snap['popup'] as Record<string, Object | null> | null;
      if (popup !== null && popup !== undefined) {
        this.hasPopup = true;
        const rawItems = Array.isArray(popup['items']) ? (popup['items'] as string[]) : [];
        const items: MenuRowItem[] = [];
        for (let i = 0; i < rawItems.length; i++) {
          items.push(this.mapMenuItem(String(rawItems[i])));
        }
        this.popupItems = items;
      } else {
        this.hasPopup = false;
        this.popupItems = [];
      }

      // Dialogs (editorChoice or alert)
      const dialog = snap['dialog'] as Record<string, Object | null> | null;
      if (dialog !== null && dialog !== undefined) {
        const dtype = String(dialog['type'] ?? '');
        this.dialogType = dtype;
        this.dialogTitle = typeof dialog['title'] === 'string' ? (dialog['title'] as string) : '';
        if (dtype === 'editorChoice') {
          this.choiceConfirmButton = typeof dialog['confirmButton'] === 'string'
            ? (dialog['confirmButton'] as string)
            : 'Continue';
          this.choiceSelected = typeof dialog['selected'] === 'string' ? (dialog['selected'] as string) : 'visual';
          this.choiceDontShowAgain = dialog['dontShowAgain'] === true;
          this.choiceShowsDontShowAgain = dialog['showsDontShowAgain'] !== false;
          this.dialogMessage = '';
          this.dialogPositive = '';
          this.dialogNegative = '';
        } else if (dtype === 'alert') {
          this.dialogMessage = typeof dialog['message'] === 'string' ? (dialog['message'] as string) : '';
          this.dialogPositive = typeof dialog['positive'] === 'string' ? (dialog['positive'] as string) : '';
          this.dialogNegative = typeof dialog['negative'] === 'string' ? (dialog['negative'] as string) : '';
        }
      } else {
        this.dialogType = '';
        this.dialogTitle = '';
        this.dialogMessage = '';
        this.dialogPositive = '';
        this.dialogNegative = '';
      }

      // Editor
      const editor = snap['editor'] as Record<string, Object | null> | null;
      if (this.activityName === 'EditSectionActivity' && editor !== null && editor !== undefined) {
        this.hasEditor = true;
        this.editorTitle = String(editor['title'] ?? '');
        this.editorSectionId = Number(editor['sectionId'] ?? 0);
        this.editorStep = String(editor['step'] ?? 'loading');
        const nextText = typeof ui['editorText'] === 'string' ? (ui['editorText'] as string) : '';
        if (this.wikitextText !== nextText) {
          this.suppressTextSync = true;
          this.wikitextText = nextText;
          this.suppressTextSync = false;
        }
      } else {
        this.hasEditor = false;
        this.editorStep = '';
        if (this.wikitextText.length > 0) {
          this.suppressTextSync = true;
          this.wikitextText = '';
          this.suppressTextSync = false;
        }
      }

      // Page
      const page = snap['page'] as Record<string, Object | null> | null;
      if (page !== null && page !== undefined) {
        this.hasPage = true;
        this.pageTitle = typeof page['title'] === 'string' ? (page['title'] as string) : 'none';
        this.pageTabCount = Number(page['tabCount'] ?? 0);
        this.pageLoading = page['isLoading'] === true;
        const rawSecs = Array.isArray(ui['sections']) ? (ui['sections'] as Record<string, Object | null>[]) : [];
        const sRows: SectionRowItem[] = [];
        for (let i = 0; i < rawSecs.length; i++) {
          const sec = rawSecs[i];
          const item = new SectionRowItem();
          item.id = Number(sec['id'] ?? 0);
          const anchor = typeof sec['anchor'] === 'string' ? (sec['anchor'] as string) : '';
          item.label = anchor.length > 0 ? `Edit §${item.id} (${anchor})` : `Edit §${item.id}`;
          sRows.push(item);
        }
        this.sections = sRows;
      } else {
        this.hasPage = false;
        this.sections = [];
      }

      // Settings preferences
      const rawPrefs = Array.isArray(ui['preferences']) ? (ui['preferences'] as Record<string, Object | null>[]) : [];
      const pRows: PrefRowItem[] = [];
      for (let i = 0; i < rawPrefs.length; i++) {
        const p = rawPrefs[i];
        const item = new PrefRowItem();
        item.key = String(p['key'] ?? '');
        const title = String(p['title'] ?? item.key);
        const vis = p['visible'] !== false;
        const sum = typeof p['summary'] === 'string' ? (p['summary'] as string) : '';
        item.visible = vis;
        if (!vis) {
          item.label = `${title} [hidden]`;
        } else if (sum.length > 0) {
          item.label = `${title} · ${sum}`;
        } else {
          item.label = title;
        }
        pRows.push(item);
      }
      this.preferences = pRows;

      // Stored prefs summary
      const prefs = (snap['prefs'] as Record<string, Object | null> | null) ?? {};
      const choice = prefs['editorModeChoice'] !== null && prefs['editorModeChoice'] !== undefined
        ? String(prefs['editorModeChoice'])
        : 'null';
      const showDlg = prefs['editorModeChoiceShowDialog'] !== null && prefs['editorModeChoiceShowDialog'] !== undefined
        ? String(prefs['editorModeChoiceShowDialog'])
        : 'null';
      this.prefsSummary = `editorModeChoice=${choice} · showDialog=${showDlg}`;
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
    Column({ space: 8 }) {
      Text('Wikipedia editing (r/50610)').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC')
      Row({ space: 8 }) {
        Text(`Activity: ${this.activityName}`).fontSize(12).layoutWeight(1)
        Button('Settings')
          .id('page_open_settings_btn')
          .height(34)
          .fontSize(12)
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openSettings' };
            this.dispatchUi(ev, 'ui: openSettings');
          })
      }.width('100%')

      Scroll() {
        Column({ space: 8 }) {
          if (this.hasPopup) {
            Column({ space: 6 }) {
              Text('Edit Section Menu').fontSize(13).fontWeight(FontWeight.Medium).width('100%')
              ForEach(this.popupItems, (item: MenuRowItem) => {
                Button(item.label)
                  .id(`edit_menu_item_${item.key}`)
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'chooseEditMenuItem', 'item': item.key };
                    this.dispatchUi(ev, `ui: chooseEditMenuItem ${item.key}`);
                  })
              }, (item: MenuRowItem) => `${item.key}:${item.label}`)
              Button('Dismiss')
                .id('edit_menu_dismiss_btn')
                .width('100%')
                .height(34)
                .fontSize(12)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'dismissEditMenu' };
                  this.dispatchUi(ev, 'ui: dismissEditMenu');
                })
            }.width('100%').padding(10).backgroundColor('#FFF8EC')
          }

          if (this.dialogType === 'editorChoice') {
            Column({ space: 6 }) {
              Text(this.dialogTitle).fontSize(14).fontWeight(FontWeight.Medium).width('100%')
              Row({ space: 8 }) {
                Button(`${this.choiceSelected === 'visual' ? '[●]' : '[ ]'} Visual`)
                  .id('editor_choice_option_visual')
                  .layoutWeight(1)
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'selectEditor', 'editor': 'visual' };
                    this.dispatchUi(ev, 'ui: selectEditor visual');
                  })
                Button(`${this.choiceSelected === 'source' ? '[●]' : '[ ]'} Source`)
                  .id('editor_choice_option_source')
                  .layoutWeight(1)
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'selectEditor', 'editor': 'source' };
                    this.dispatchUi(ev, 'ui: selectEditor source');
                  })
              }.width('100%')
              Button(`${this.choiceDontShowAgain ? '[x]' : '[ ]'} Don't show again${this.choiceShowsDontShowAgain ? '' : ' (disabled)'}`)
                .id('editor_choice_dont_show_again')
                .width('100%')
                .height(34)
                .fontSize(12)
                .enabled(this.choiceShowsDontShowAgain)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'toggleDontShowAgain' };
                  this.dispatchUi(ev, 'ui: toggleDontShowAgain');
                })
              Row({ space: 8 }) {
                Button('Cancel')
                  .id('editor_choice_cancel_btn')
                  .layoutWeight(1)
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'cancelEditorChoice' };
                    this.dispatchUi(ev, 'ui: cancelEditorChoice');
                  })
                Button(this.choiceConfirmButton)
                  .id('editor_choice_confirm_btn')
                  .layoutWeight(1)
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'confirmEditorChoice' };
                    this.dispatchUi(ev, 'ui: confirmEditorChoice');
                  })
              }.width('100%')
            }.width('100%').padding(10).backgroundColor('#F5F8FF')
          } else if (this.dialogType === 'alert') {
            Column({ space: 6 }) {
              if (this.dialogTitle.length > 0) {
                Text(this.dialogTitle).fontSize(14).fontWeight(FontWeight.Medium).width('100%')
              }
              if (this.dialogMessage.length > 0) {
                Text(this.dialogMessage).fontSize(12).width('100%')
              }
              Row({ space: 8 }) {
                if (this.dialogNegative.length > 0) {
                  Button(this.dialogNegative)
                    .id('dialog_negative_btn')
                    .layoutWeight(1)
                    .height(36)
                    .fontSize(12)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'dialogNegative' };
                      this.dispatchUi(ev, 'ui: dialogNegative');
                    })
                }
                if (this.dialogPositive.length > 0) {
                  Button(this.dialogPositive)
                    .id('dialog_positive_btn')
                    .layoutWeight(1)
                    .height(36)
                    .fontSize(12)
                    .onClick(() => {
                      const ev: Record<string, Object> = { 'name': 'dialogPositive' };
                      this.dispatchUi(ev, 'ui: dialogPositive');
                    })
                }
              }.width('100%')
            }.width('100%').padding(10).backgroundColor('#FFEBEE')
          }

          if (this.hasEditor) {
            Column({ space: 6 }) {
              Text(`Source Editor · ${this.editorTitle} · §${this.editorSectionId} · ${this.editorStep}`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              if (this.editorStep === 'editing') {
                TextArea({ placeholder: 'Wikitext...', text: this.wikitextText })
                  .id('editor_wikitext_input')
                  .width('100%')
                  .height(72)
                  .onChange((val: string) => {
                    if (this.suppressTextSync) {
                      return;
                    }
                    this.wikitextText = val;
                    const ev: Record<string, Object> = { 'name': 'typeWikitext', 'text': val };
                    this.dispatchUi(ev, 'ui: typeWikitext');
                  })
                Row({ space: 8 }) {
                  Button('Clear')
                    .id('editor_wikitext_clear_btn')
                    .layoutWeight(1)
                    .height(36)
                    .fontSize(12)
                    .onClick(() => {
                      this.suppressTextSync = true;
                      this.wikitextText = '';
                      this.suppressTextSync = false;
                      const ev: Record<string, Object> = { 'name': 'typeWikitext', 'text': '' };
                      this.dispatchUi(ev, 'ui: clear wikitext');
                    })
                }.width('100%')
              } else if (this.editorStep === 'preview' || this.editorStep === 'summary') {
                Text(this.wikitextText).fontSize(12).width('100%').padding(6).backgroundColor('#FFFFFF')
              } else {
                Text(`State: ${this.editorStep}`).fontSize(12).width('100%')
              }
              if (this.editorStep === 'editing' || this.editorStep === 'preview' || this.editorStep === 'summary') {
                Button(this.editorStep === 'editing' ? 'Preview' : (this.editorStep === 'preview' ? 'Next' : 'Publish'))
                  .id('editor_next_btn')
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'editorNext' };
                    this.dispatchUi(ev, 'ui: editorNext');
                  })
              }
            }.width('100%').padding(10).backgroundColor('#F0F7F4')
          } else if (this.hasPage) {
            Column({ space: 6 }) {
              Text(`Page: ${this.pageTitle} · tabs=${this.pageTabCount}${this.pageLoading ? ' · loading' : ''}`)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .width('100%')
              Button('Edit article')
                .id('page_edit_article_btn')
                .width('100%')
                .height(36)
                .fontSize(12)
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'tapEditArticle' };
                  this.dispatchUi(ev, 'ui: tapEditArticle');
                })
              ForEach(this.sections, (sec: SectionRowItem) => {
                Button(sec.label)
                  .id(`page_edit_pencil_${sec.id}`)
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'tapEditPencil', 'sectionId': sec.id };
                    this.dispatchUi(ev, `ui: tapEditPencil ${sec.id}`);
                  })
              }, (sec: SectionRowItem) => `${sec.id}:${sec.label}`)
            }.width('100%').padding(10).backgroundColor('#EEF2F7')
          }

          if (this.preferences.length > 0) {
            Column({ space: 6 }) {
              Text('Settings').fontSize(13).fontWeight(FontWeight.Medium).width('100%')
              ForEach(this.preferences, (pref: PrefRowItem) => {
                Button(pref.label)
                  .id(`settings_pref_${pref.key}`)
                  .width('100%')
                  .height(36)
                  .fontSize(12)
                  .enabled(pref.visible)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'tapPreference', 'key': pref.key };
                    this.dispatchUi(ev, `ui: tapPreference ${pref.key}`);
                  })
              }, (pref: PrefRowItem) => `${pref.key}:${pref.label}:${pref.visible}`)
            }.width('100%').padding(10).backgroundColor('#F3F6EE')
          }

          Text(`Prefs: ${this.prefsSummary}`).fontSize(11).fontColor('#666666').width('100%')
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}

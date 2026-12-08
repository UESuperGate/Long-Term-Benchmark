import { common } from '@kit.AbilityKit';
import { PrepublishTagsOwner } from '../benchmark/PrepublishTagsOwner';

class PickerTermRow {
  id: number = 0;
  label: string = '';
}

class ParentOptRow {
  id: number = 0;
  name: string = '';
}

class TagSettingsRow {
  id: number = 0;
  name: string = '';
}

/** Screen entry for WordPress final (27.6): interactive prepublish tag pills, suggestions, picker, and settings. */
@Entry
@Component
struct Index {
  @StorageProp('appManagedByHarness') managedByHarness: boolean = false;
  @StorageProp('appLiveStep') liveStep: string = 'Ready';
  @StorageProp('appLiveSummary') @Watch('onSnapshotChanged') summary: string = '{}';
  @StorageProp('appUiRevision') @Watch('onSnapshotChanged') uiRevision: number = 0;

  @State postSummary: string = 'draft';
  @State prepublishScreen: string = '';
  @State homeTagsSummary: string = 'Add tags';
  @State homeCategoriesSummary: string = '';
  @State selectedTags: string[] = [];
  @State tagSuggestions: string[] = [];
  @State hasPicker: boolean = false;
  @State pickerError: string = '';
  @State showAddDialog: boolean = false;
  @State pickerTerms: PickerTermRow[] = [];
  @State parentOptions: ParentOptRow[] = [];
  @State detailActive: boolean = false;
  @State catDeleteStatus: string = 'IDLE';
  @State settingsTags: TagSettingsRow[] = [];

  @State tagsInputText: string = '';
  @State pickerSearchText: string = '';
  @State addTermNameText: string = '';

  private owner: PrepublishTagsOwner | null = null;
  private selectedParentId: number | null = null;
  private suppressTextSync: boolean = false;

  aboutToAppear(): void {
    const owner = new PrepublishTagsOwner(getContext(this) as common.UIAbilityContext);
    this.owner = owner;
    AppStorage.setOrCreate('appScreenOwner', owner);
    if (!this.managedByHarness) {
      const given: Record<string, Object> = {};
      owner.mount(given);
      const initialEvent: Record<string, Object> = { 'name': 'openPrepublish' };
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

  onBackPress(): boolean {
    const ev: Record<string, Object> = { 'name': 'prepublishDeviceBack' };
    this.dispatchUi(ev, 'ui: prepublishDeviceBack');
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

  private parseSummary(raw: string): void {
    if (!raw || raw[0] !== '{') {
      return;
    }
    try {
      const snap = JSON.parse(raw) as Record<string, Object | null>;
      const post = (snap['post'] as Record<string, Object | null> | null) ?? {};
      this.postSummary = `${String(post['status'] ?? 'draft')} | synced=${post['isSynced'] === true}`;

      const pre = (snap['prepublish'] as Record<string, Object | null> | null) ?? {};
      this.prepublishScreen = typeof pre['currentScreen'] === 'string' ? (pre['currentScreen'] as string) : '';
      this.homeTagsSummary = typeof pre['homeTagsSummary'] === 'string' ? (pre['homeTagsSummary'] as string) : 'Add tags';
      this.homeCategoriesSummary = typeof pre['homeCategoriesSummary'] === 'string'
        ? (pre['homeCategoriesSummary'] as string)
        : '';

      const tsScreen = pre['tagsScreen'] as Record<string, Object | null> | null;
      if (tsScreen !== null && tsScreen !== undefined) {
        this.selectedTags = Array.isArray(tsScreen['selectedTags'])
          ? (tsScreen['selectedTags'] as string[]).slice()
          : [];
        this.tagSuggestions = Array.isArray(tsScreen['suggestions'])
          ? (tsScreen['suggestions'] as string[]).slice()
          : [];
        const filterVal = typeof tsScreen['currentFilter'] === 'string' ? (tsScreen['currentFilter'] as string) : '';
        if (filterVal.length === 0 && this.tagsInputText.length > 0) {
          this.suppressTextSync = true;
          this.tagsInputText = '';
          this.suppressTextSync = false;
        }
      } else {
        this.selectedTags = [];
        this.tagSuggestions = [];
      }

      const picker = snap['termPicker'] as Record<string, Object | null> | null;
      if (picker !== null && picker !== undefined) {
        this.hasPicker = true;
        this.pickerError = typeof picker['error'] === 'string' ? (picker['error'] as string) : '';
        this.showAddDialog = picker['showAddDialog'] === true;
        const nextQuery = typeof picker['searchQuery'] === 'string' ? (picker['searchQuery'] as string) : '';
        if (nextQuery.length === 0 && this.pickerSearchText.length > 0) {
          this.suppressTextSync = true;
          this.pickerSearchText = '';
          this.suppressTextSync = false;
        }

        const rawTerms = Array.isArray(picker['terms']) ? (picker['terms'] as Record<string, Object | null>[]) : [];
        const rows: PickerTermRow[] = [];
        for (let i = 0; i < rawTerms.length; i++) {
          const r = new PickerTermRow();
          r.id = Number(rawTerms[i]['id'] ?? 0);
          const nm = String(rawTerms[i]['name'] ?? '');
          const lvl = Number(rawTerms[i]['level'] ?? 0);
          const indent = lvl > 0 ? '  '.repeat(lvl) : '';
          const sel = rawTerms[i]['isSelected'] === true;
          r.label = `${indent}${sel ? '[x]' : '[ ]'} ${nm} (#${r.id})`;
          rows.push(r);
        }
        this.pickerTerms = rows;

        const rawParents = Array.isArray(picker['parentOptions'])
          ? (picker['parentOptions'] as Record<string, Object | null>[])
          : [];
        const pRows: ParentOptRow[] = [];
        for (let i = 0; i < rawParents.length; i++) {
          const p = new ParentOptRow();
          p.id = Number(rawParents[i]['id'] ?? 0);
          p.name = String(rawParents[i]['name'] ?? '');
          pRows.push(p);
        }
        this.parentOptions = pRows;
      } else {
        this.hasPicker = false;
        this.pickerTerms = [];
        this.parentOptions = [];
        this.showAddDialog = false;
      }

      const cats = (snap['categoriesSettings'] as Record<string, Object | null> | null) ?? {};
      this.detailActive = cats['detailActive'] === true;
      this.catDeleteStatus = String(cats['deleteStatus'] ?? 'IDLE');

      const ts = (snap['tagsSettings'] as Record<string, Object | null> | null) ?? {};
      const tIds = Array.isArray(ts['tagIds']) ? (ts['tagIds'] as number[]) : [];
      const tNames = Array.isArray(ts['tagNames']) ? (ts['tagNames'] as string[]) : [];
      const sRows: TagSettingsRow[] = [];
      for (let i = 0; i < tIds.length; i++) {
        const sr = new TagSettingsRow();
        sr.id = tIds[i];
        sr.name = i < tNames.length ? tNames[i] : `#${sr.id}`;
        sRows.push(sr);
      }
      this.settingsTags = sRows;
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
      Text('WordPress Prepublish Tags & Taxonomies').fontSize(17).fontWeight(FontWeight.Bold)
      Text(this.liveStep).fontSize(11).fontColor('#3366CC')
      Row({ space: 8 }) {
        Button('Open Prepublish')
          .id('wp_open_prepublish')
          .onClick(() => {
            const ev: Record<string, Object> = { 'name': 'openPrepublish' };
            this.dispatchUi(ev, 'ui: openPrepublish');
          })
        Text(`Post: ${this.postSummary}`).fontSize(11).layoutWeight(1)
      }.width('100%')

      Scroll() {
        Column({ space: 10 }) {
          if (this.prepublishScreen === 'HOME') {
            Column({ space: 8 }) {
              Text('Prepublish Home').fontSize(14).fontWeight(FontWeight.Medium)
              Button(`Tags: ${this.homeTagsSummary}`)
                .id('prepublish_tags_row')
                .width('100%')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'prepublishOpenTags' };
                  this.dispatchUi(ev, 'ui: prepublishOpenTags');
                })
              if (this.homeCategoriesSummary.length > 0) {
                Text(`Categories: ${this.homeCategoriesSummary}`).fontSize(12).width('100%')
              }
              Row({ space: 8 }) {
                Button('Dismiss')
                  .id('prepublish_sheet_dismiss')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'prepublishDragDismiss' };
                    this.dispatchUi(ev, 'ui: prepublishDragDismiss');
                  })
                Button('Publish')
                  .id('prepublish_publish_btn')
                  .layoutWeight(1)
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'prepublishPublish' };
                    this.dispatchUi(ev, 'ui: prepublishPublish');
                  })
              }.width('100%')
            }.width('100%').padding(10).backgroundColor('#F0F7F4')
          } else if (this.prepublishScreen === 'TAGS') {
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                Button('Back')
                  .id('prepublish_tags_toolbar_back')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'prepublishTagsToolbarBack' };
                    this.dispatchUi(ev, 'ui: prepublishTagsToolbarBack');
                  })
                Button('Add')
                  .id('prepublish_tags_add_btn')
                  .onClick(() => {
                    const tagVal = this.tagsInputText;
                    this.suppressTextSync = true;
                    this.tagsInputText = '';
                    this.suppressTextSync = false;
                    const ev: Record<string, Object> = { 'name': 'prepublishTagsAddTag', 'tag': tagVal };
                    this.dispatchUi(ev, 'ui: prepublishTagsAddTag');
                  })
                Button('Dismiss')
                  .id('prepublish_sheet_dismiss')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'prepublishDragDismiss' };
                    this.dispatchUi(ev, 'ui: prepublishDragDismiss');
                  })
              }.width('100%')

              ForEach(this.selectedTags, (tag: string) => {
                Button(`${tag}  ×`)
                  .id(`prepublish_tag_chip_remove_${tag}`)
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'prepublishTagsRemoveTag', 'tag': tag };
                    this.dispatchUi(ev, `ui: remove chip ${tag}`);
                  })
              }, (tag: string) => tag)

              TextArea({ placeholder: 'Enter tags...', text: this.tagsInputText })
                .id('prepublish_tags_input')
                .width('100%')
                .height(64)
                .onChange((val: string) => {
                  this.tagsInputText = val;
                  if (this.suppressTextSync) {
                    return;
                  }
                  const ev: Record<string, Object> = { 'name': 'prepublishTagsTypeInput', 'text': val };
                  this.dispatchUi(ev, 'ui: prepublishTagsTypeInput');
                })
                .onKeyEvent((ev: KeyEvent) => {
                  if (ev.type === KeyType.Down && ev.keyCode === 2055 && this.tagsInputText.length === 0) {
                    const bEv: Record<string, Object> = { 'name': 'prepublishTagsBackspace' };
                    this.dispatchUi(bEv, 'ui: prepublishTagsBackspace');
                  }
                })

              ForEach(this.tagSuggestions, (sug: string) => {
                Button(`+ ${sug}`)
                  .id(`prepublish_tag_suggestion_${sug}`)
                  .width('100%')
                  .onClick(() => {
                    this.suppressTextSync = true;
                    this.tagsInputText = '';
                    this.suppressTextSync = false;
                    const ev: Record<string, Object> = { 'name': 'prepublishTagsAddTag', 'tag': sug };
                    this.dispatchUi(ev, `ui: tap suggestion ${sug}`);
                  })
              }, (sug: string) => sug)
            }.width('100%').padding(10).backgroundColor('#F0F7F4')
          }

          if (this.hasPicker) {
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                Button('+ Add')
                  .id('picker_add_term_btn')
                  .onClick(() => {
                    this.selectedParentId = null;
                    const ev: Record<string, Object> = { 'name': 'pickerOpenAddDialog' };
                    this.dispatchUi(ev, 'ui: pickerOpenAddDialog');
                  })
                Button('Clear')
                  .id('picker_search_clear_btn')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'pickerSearch', 'query': '' };
                    this.dispatchUi(ev, 'ui: pickerSearch clear');
                  })
                Button('Save')
                  .id('picker_save_btn')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'pickerSave' };
                    this.dispatchUi(ev, 'ui: pickerSave');
                  })
              }.width('100%')

              TextInput({ placeholder: 'Search terms...', text: this.pickerSearchText })
                .id('picker_search_input')
                .width('100%')
                .onChange((val: string) => {
                  this.pickerSearchText = val;
                  if (this.suppressTextSync) {
                    return;
                  }
                  const ev: Record<string, Object> = { 'name': 'pickerSearch', 'query': val };
                  this.dispatchUi(ev, 'ui: pickerSearch');
                })

              if (this.showAddDialog) {
                Column({ space: 6 }) {
                  Button('Confirm Create Term')
                    .id('picker_add_confirm_btn')
                    .width('100%')
                    .onClick(() => {
                      const ev: Record<string, Object> = {
                        'name': 'pickerConfirmAddTerm',
                        'termName': this.addTermNameText,
                      };
                      if (this.selectedParentId !== null) {
                        ev['parentId'] = this.selectedParentId;
                      }
                      this.suppressTextSync = true;
                      this.addTermNameText = '';
                      this.suppressTextSync = false;
                      this.selectedParentId = null;
                      this.dispatchUi(ev, 'ui: pickerConfirmAddTerm');
                    })
                  TextInput({ placeholder: 'New term name', text: this.addTermNameText })
                    .id('picker_add_name_input')
                    .width('100%')
                    .onChange((val: string) => {
                      this.addTermNameText = val;
                    })
                  ForEach(this.parentOptions, (p: ParentOptRow) => {
                    Button(`Parent: ${p.name} (#${p.id})`)
                      .id(`picker_add_parent_${p.id}`)
                      .width('100%')
                      .onClick(() => {
                        this.selectedParentId = p.id;
                      })
                  }, (p: ParentOptRow) => `${p.id}`)
                }.width('100%').padding(8).backgroundColor('#DCE8FF')
              }

              if (this.pickerError.length > 0) {
                Text(`Picker error: ${this.pickerError}`).fontSize(12).fontColor('#B00020').width('100%')
                Button('Retry')
                  .id('picker_retry_btn')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'pickerRetry' };
                    this.dispatchUi(ev, 'ui: pickerRetry');
                  })
              }

              ForEach(this.pickerTerms, (row: PickerTermRow) => {
                Button(row.label)
                  .id(`picker_term_row_${row.id}`)
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'pickerToggleTerm', 'termId': row.id };
                    this.dispatchUi(ev, `ui: pickerToggleTerm ${row.id}`);
                  })
              }, (row: PickerTermRow) => `${row.id}:${row.label}`)
            }.width('100%').padding(10).backgroundColor('#F5F8FF')
          }

          if (this.detailActive) {
            Column({ space: 6 }) {
              Text(`Category Detail (${this.catDeleteStatus})`).fontSize(12)
              Button('Delete Category')
                .id('category_delete_btn')
                .width('100%')
                .onClick(() => {
                  const ev: Record<string, Object> = { 'name': 'deleteCategory' };
                  this.dispatchUi(ev, 'ui: deleteCategory');
                })
            }.width('100%').padding(10).backgroundColor('#F9F2F4')
          }

          if (this.settingsTags.length > 0) {
            Column({ space: 6 }) {
              ForEach(this.settingsTags, (t: TagSettingsRow) => {
                Button(`Delete Tag: ${t.name} (#${t.id})`)
                  .id(`tag_delete_btn_${t.id}`)
                  .width('100%')
                  .onClick(() => {
                    const ev: Record<string, Object> = { 'name': 'deleteTag', 'remoteTermId': t.id };
                    this.dispatchUi(ev, `ui: deleteTag ${t.id}`);
                  })
              }, (t: TagSettingsRow) => `${t.id}:${t.name}`)
            }.width('100%').padding(10).backgroundColor('#F3F6EE')
          }
        }.width('100%')
      }.align(Alignment.TopStart).layoutWeight(1).width('100%')
    }.width('100%').height('100%').padding(12)
  }
}

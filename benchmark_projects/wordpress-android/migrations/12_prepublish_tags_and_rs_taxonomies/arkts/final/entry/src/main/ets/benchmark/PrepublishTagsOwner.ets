import { common } from '@kit.AbilityKit';
import { TaxonomyRsApiRestClient } from '../fluxc/network/rest/wpapi/taxonomy/TaxonomyRsApiRestClient';
import { TaxonomyStore } from '../fluxc/store/TaxonomyStore';
import {
  OnTaxonomyChanged, OnTermUploaded, PostModel, SiteModel, TaxonomyAction, TaxonomySubscriber, TermModel,
  WpRequestResult
} from '../sdk/Sdk';
import {
  DeleteCategoryUseCase, EditPostRepository, GetCategoriesUseCase, GetPostTagsUseCase, UpdatePostTagsUseCase
} from '../ui/posts/PostTaxonomyUseCases';
import { PrepublishingScreen, PrepublishingViewModel } from '../ui/posts/prepublishing/PrepublishingViewModel';
import { PrepublishingHomeViewModel } from '../ui/posts/prepublishing/home/PrepublishingHomeViewModel';
import { PrepublishingTagsViewModel } from '../ui/posts/prepublishing/tags/PrepublishingTagsViewModel';
import { TermSelectionEvent } from '../ui/postsrs/terms/TermSelectionModels';
import { TermSelectionViewModel } from '../ui/postsrs/terms/TermSelectionViewModel';
import { SiteSettingsTagListController } from '../ui/prefs/SiteSettingsTagListController';
import { CategoryDetailViewModel } from '../ui/prefs/categories/detail/CategoryDetailViewModel';
import { CategoriesListViewModel } from '../ui/prefs/categories/list/CategoriesListViewModel';
import { RsSiteRestClient } from '../ui/rs/data/RsSiteRestClient';
import { TermsViewModel } from '../ui/taxonomies/TermsViewModel';
import { EffectLog, FixtureServer } from './sdk/FixtureServer';

function strVal(obj: Record<string, Object>, key: string, fallback: string = ''): string {
  const v = obj[key];
  return typeof v === 'string' ? v : fallback;
}

function numVal(obj: Record<string, Object>, key: string, fallback: number = 0): number {
  const v = obj[key];
  return typeof v === 'number' ? v : fallback;
}

function boolVal(obj: Record<string, Object>, key: string, fallback: boolean = false): boolean {
  const v = obj[key];
  return typeof v === 'boolean' ? v : fallback;
}

function numList(raw: Object | undefined): number[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const arr = raw as Object[];
  const out: number[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] === 'number') {
      out.push(arr[i] as number);
    }
  }
  return out;
}

function strList(raw: Object | undefined): string[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const arr = raw as Object[];
  const out: string[] = [];
  for (let i = 0; i < arr.length; i++) {
    if (typeof arr[i] === 'string') {
      out.push(arr[i] as string);
    }
  }
  return out;
}

class TagsSiteSubscriber implements TaxonomySubscriber {
  private taxonomyStore: TaxonomyStore;
  private targetSite: SiteModel;
  private vm: PrepublishingTagsViewModel;

  constructor(taxonomyStore: TaxonomyStore, targetSite: SiteModel, vm: PrepublishingTagsViewModel) {
    this.taxonomyStore = taxonomyStore;
    this.targetSite = targetSite;
    this.vm = vm;
  }

  onTaxonomyChanged(event: OnTaxonomyChanged): void {
    if (event.causeOfChange === TaxonomyAction.FETCH_TAGS && !event.isError) {
      const tags = this.taxonomyStore.getTagsForSite(this.targetSite);
      const names: string[] = [];
      for (let i = 0; i < tags.length; i++) {
        names.push(tags[i].name);
      }
      this.vm.onSiteTagsChanged(names);
    }
  }

  onTermUploaded(event: OnTermUploaded): void {}
}

export class PrepublishTagsOwner {
  private context: common.UIAbilityContext;
  private log: EffectLog = new EffectLog();
  private trace: string[] = [];

  private server: FixtureServer | null = null;
  private restClient: TaxonomyRsApiRestClient | null = null;
  private taxonomyStore: TaxonomyStore | null = null;
  private rsSiteRestClient: RsSiteRestClient | null = null;
  private editPostRepository: EditPostRepository | null = null;
  private getPostTagsUseCase: GetPostTagsUseCase = new GetPostTagsUseCase();
  private updatePostTagsUseCase: UpdatePostTagsUseCase = new UpdatePostTagsUseCase();
  private getCategoriesUseCase: GetCategoriesUseCase | null = null;
  private deleteCategoryUseCase: DeleteCategoryUseCase | null = null;
  private termsViewModel: TermsViewModel | null = null;

  private sitesById: Map<number, SiteModel> = new Map<number, SiteModel>();
  private defaultSiteId: number = 1;
  private post: PostModel = new PostModel();
  private isPostSynced: boolean = false;

  private categoriesListVm: CategoriesListViewModel | null = null;
  private categoryDetailVm: CategoryDetailViewModel | null = null;
  private tagsSettingsCtrl: SiteSettingsTagListController | null = null;
  private termPickerVm: TermSelectionViewModel | null = null;
  private prepublishingVm: PrepublishingViewModel | null = null;
  private prepublishingHomeVm: PrepublishingHomeViewModel | null = null;
  private prepublishingTagsVm: PrepublishingTagsViewModel | null = null;
  private tagsSiteSubscriber: TagsSiteSubscriber | null = null;
  private lastSavedSelection: number[] = [];
  private pickerIsCategories: boolean = true;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  mount(given: Record<string, Object>): void {
    this.log = new EffectLog();
    this.trace = ['PrepublishTagsOwner.mount'];
    const server = new FixtureServer(given, this.log);
    this.server = server;
    const restClient = new TaxonomyRsApiRestClient(server, server);
    this.restClient = restClient;
    const taxonomyStore = new TaxonomyStore(server, restClient, server);
    this.taxonomyStore = taxonomyStore;
    this.rsSiteRestClient = new RsSiteRestClient(server);
    this.getCategoriesUseCase = new GetCategoriesUseCase(taxonomyStore);
    this.deleteCategoryUseCase = new DeleteCategoryUseCase(taxonomyStore);
    this.termsViewModel = new TermsViewModel(server, server);

    this.sitesById.clear();
    const rawSite = given['site'] as Record<string, Object> | undefined;
    const mainSite = rawSite !== undefined && rawSite !== null ? this.parseSite(rawSite) : new SiteModel();
    this.defaultSiteId = mainSite.id;
    this.sitesById.set(mainSite.id, mainSite);

    const rawExtra = given['extraSites'];
    if (Array.isArray(rawExtra)) {
      const arr = rawExtra as Object[];
      for (let i = 0; i < arr.length; i++) {
        const extra = this.parseSite(arr[i] as Record<string, Object>);
        this.sitesById.set(extra.id, extra);
      }
    }

    const postJson = (given['post'] as Record<string, Object> | undefined) ?? {};
    this.post = new PostModel(
      numVal(postJson, 'localPostId', 10),
      numVal(postJson, 'localSiteId', this.defaultSiteId),
      numVal(postJson, 'remotePostId', 101),
      strVal(postJson, 'title', 'Draft Post'),
      '',
      strVal(postJson, 'status', 'draft'),
      false,
      numList(postJson['categoryIds']),
      strList(postJson['tagNames']),
      [],
    );
    this.editPostRepository = new EditPostRepository(this.post, server);
    this.isPostSynced = false;

    this.categoriesListVm = null;
    this.categoryDetailVm = null;
    this.tagsSettingsCtrl = null;
    this.termPickerVm = null;
    this.prepublishingVm = null;
    this.prepublishingHomeVm = null;
    this.prepublishingTagsVm = null;
    this.tagsSiteSubscriber = null;
    this.lastSavedSelection = [];
  }

  private parseSite(json: Record<string, Object>): SiteModel {
    const originStr = strVal(json, 'origin', 'APP_PASSWORD');
    let origin = SiteModel.ORIGIN_APP_PASSWORD;
    if (originStr === 'WPCOM_REST') {
      origin = SiteModel.ORIGIN_WPCOM_REST;
    } else if (originStr === 'XMLRPC') {
      origin = SiteModel.ORIGIN_XMLRPC;
    }
    const userRaw = strVal(json, 'apiRestUsername', '');
    const passRaw = strVal(json, 'apiRestPassword', '');
    return new SiteModel(
      numVal(json, 'id', 1),
      numVal(json, 'siteId', 1),
      strVal(json, 'url', 'https://example.blog'),
      strVal(json, 'role', 'administrator'),
      boolVal(json, 'isWpCom', false),
      boolVal(json, 'isJetpackConnected', false),
      origin,
      userRaw.length > 0 ? userRaw : null,
      passRaw.length > 0 ? passRaw : null,
      boolVal(json, 'hasCapabilityManageCategories', true),
      boolVal(json, 'hasCapabilityPublishPosts', true),
    );
  }

  private siteFor(event: Record<string, Object>): SiteModel {
    const sid = numVal(event, 'siteId', this.defaultSiteId);
    const found = this.sitesById.get(sid);
    if (found !== undefined) {
      return found;
    }
    const fallback = this.sitesById.get(this.defaultSiteId);
    return fallback !== undefined ? fallback : new SiteModel(sid);
  }

  private handleTagsBackNavigation(): void {
    if (this.prepublishingTagsVm === null || this.server === null) {
      return;
    }
    this.prepublishingTagsVm.commitPendingTag();
    if (this.prepublishingTagsVm.wereTagsChanged()) {
      this.server.track('EDITOR_POST_TAGS_CHANGED');
    }
    this.prepublishingTagsVm.onBackButtonClicked();
    if (this.prepublishingHomeVm !== null) {
      this.prepublishingHomeVm.refreshSummary();
    }
  }

  async dispatch(event: Record<string, Object>): Promise<void> {
    const name = strVal(event, 'name');
    if (name === 'sequence') {
      const steps = event['steps'] as Object[];
      for (let i = 0; i < steps.length; i++) {
        await this.dispatch(steps[i] as Record<string, Object>);
      }
      return;
    }
    this.trace.push(`PrepublishTagsOwner.${name}`);
    const server = this.server!;
    const taxonomyStore = this.taxonomyStore!;
    const getCategoriesUseCase = this.getCategoriesUseCase!;
    const deleteCategoryUseCase = this.deleteCategoryUseCase!;

    switch (name) {
      case 'fetchTerms': {
        const tax = strVal(event, 'taxonomy');
        const targetSite = this.siteFor(event);
        if (tax === TaxonomyStore.DEFAULT_TAXONOMY_CATEGORY) {
          taxonomyStore.fetchCategories(targetSite);
        } else {
          taxonomyStore.fetchTags(targetSite);
        }
        break;
      }
      case 'fetchTermsViaTermsViewModel': {
        this.termsViewModel!.loadTerms(this.siteFor(event), strVal(event, 'taxonomy'));
        break;
      }
      case 'createTaxonomyTerm': {
        const targetSite = this.siteFor(event);
        const termName = strVal(event, 'termName').length > 0 ? strVal(event, 'termName') : strVal(event, 'name');
        taxonomyStore.pushTerm(
          targetSite,
          new TermModel(
            0,
            targetSite.id,
            0,
            strVal(event, 'taxonomy'),
            termName,
            '',
            '',
            numVal(event, 'parentRemoteId', 0),
          ),
        );
        break;
      }
      case 'openCategoriesSettings': {
        if (this.categoriesListVm !== null) {
          this.categoriesListVm.onCleared();
        }
        this.categoriesListVm = new CategoriesListViewModel(getCategoriesUseCase, server, server);
        this.categoriesListVm.start(this.siteFor(event));
        break;
      }
      case 'openCategoryDetail': {
        if (this.categoryDetailVm !== null) {
          this.categoryDetailVm.onCleared();
        }
        this.categoryDetailVm = new CategoryDetailViewModel(
          server,
          getCategoriesUseCase,
          deleteCategoryUseCase,
          server,
          this.siteFor(event),
        );
        this.categoryDetailVm.start(numVal(event, 'remoteTermId'));
        break;
      }
      case 'deleteCategory': {
        if (event['remoteTermId'] !== undefined && this.categoryDetailVm === null) {
          this.categoryDetailVm = new CategoryDetailViewModel(
            server,
            getCategoriesUseCase,
            deleteCategoryUseCase,
            server,
            this.siteFor(event),
          );
          this.categoryDetailVm.start(numVal(event, 'remoteTermId'));
        }
        if (this.categoryDetailVm !== null) {
          this.categoryDetailVm.deleteCategory();
        }
        break;
      }
      case 'openTagsSettings': {
        if (this.tagsSettingsCtrl !== null) {
          this.tagsSettingsCtrl.onCleared();
        }
        this.tagsSettingsCtrl = new SiteSettingsTagListController(taxonomyStore, server, server);
        this.tagsSettingsCtrl.start(this.siteFor(event));
        break;
      }
      case 'deleteTag': {
        if (this.tagsSettingsCtrl !== null) {
          this.tagsSettingsCtrl.deleteTag(numVal(event, 'remoteTermId'));
        }
        break;
      }
      case 'openTermPicker': {
        const targetSite = this.siteFor(event);
        this.pickerIsCategories = boolVal(event, 'isCategories', true);
        const selectedIds = numList(event['selectedIds']);
        this.termPickerVm = new TermSelectionViewModel(
          this.pickerIsCategories,
          selectedIds,
          targetSite,
          this.rsSiteRestClient!,
          server,
          server,
          (ev: TermSelectionEvent): void => {
            if (ev.kind === 'FinishWithSelection') {
              this.lastSavedSelection = ev.selectedIds.slice();
              server.emitFinishWithSelection(ev.selectedIds);
            } else if (ev.kind === 'ShowSnackbar') {
              server.showSnackbar(ev.message);
            }
          },
        );
        break;
      }
      case 'pickerToggleTerm': {
        if (this.termPickerVm !== null) {
          this.termPickerVm.onTermToggled(numVal(event, 'termId'));
        }
        break;
      }
      case 'pickerSearch': {
        if (this.termPickerVm !== null) {
          this.termPickerVm.onSearchQueryChanged(strVal(event, 'query'));
        }
        break;
      }
      case 'pickerRetry': {
        if (this.termPickerVm !== null) {
          this.termPickerVm.retry();
        }
        break;
      }
      case 'pickerLoadMore':
        break;
      case 'pickerOpenAddDialog': {
        if (this.termPickerVm !== null) {
          this.termPickerVm.onAddTermClicked();
        }
        break;
      }
      case 'pickerConfirmAddTerm': {
        if (this.termPickerVm !== null) {
          const parentId = typeof event['parentId'] === 'number' ? (event['parentId'] as number) : null;
          const termName = strVal(event, 'termName').length > 0 ? strVal(event, 'termName') : strVal(event, 'name');
          this.termPickerVm.onAddTermConfirmed(termName, parentId);
        }
        break;
      }
      case 'pickerSave': {
        if (this.termPickerVm !== null) {
          this.termPickerVm.onSaveClicked();
        }
        break;
      }
      case 'applyPickerSelectionToPost': {
        if (this.pickerIsCategories) {
          this.post.categoryIdList = this.lastSavedSelection.slice();
        } else {
          this.post.tagIdList = this.lastSavedSelection.slice();
        }
        if (this.prepublishingHomeVm !== null) {
          this.prepublishingHomeVm.refreshSummary();
        }
        if (boolVal(event, 'syncRemote', false)) {
          this.syncPostToServer();
        }
        break;
      }
      case 'openPrepublish': {
        const targetSite = this.siteFor(event);
        this.prepublishingVm = new PrepublishingViewModel(taxonomyStore);
        this.prepublishingVm.onTriggerDeviceBack = (screen: PrepublishingScreen): void => {
          if (screen === PrepublishingScreen.TAGS) {
            this.handleTagsBackNavigation();
          }
        };
        this.prepublishingVm.start(targetSite);
        this.prepublishingHomeVm = new PrepublishingHomeViewModel(
          this.getPostTagsUseCase,
          getCategoriesUseCase,
          server,
        );
        this.prepublishingHomeVm.start(this.editPostRepository!, targetSite);
        break;
      }
      case 'prepublishOpenTags': {
        const targetSite = this.siteFor(event);
        if (this.prepublishingVm !== null) {
          this.prepublishingVm.navigateTo(PrepublishingScreen.TAGS);
        }
        const siteTerms = taxonomyStore.getTagsForSite(targetSite);
        const siteTagNames: string[] = [];
        for (let i = 0; i < siteTerms.length; i++) {
          siteTagNames.push(siteTerms[i].name);
        }
        const vm = new PrepublishingTagsViewModel(
          this.getPostTagsUseCase,
          this.updatePostTagsUseCase,
          server,
        );
        vm.onNavigateToHome = (): void => {
          if (this.prepublishingVm !== null) {
            this.prepublishingVm.onBackClicked();
          }
          if (this.prepublishingHomeVm !== null) {
            this.prepublishingHomeVm.refreshSummary();
          }
        };
        vm.start(this.editPostRepository!, siteTagNames);
        this.prepublishingTagsVm = vm;
        if (this.tagsSiteSubscriber !== null) {
          server.unregister(this.tagsSiteSubscriber);
        }
        this.tagsSiteSubscriber = new TagsSiteSubscriber(taxonomyStore, targetSite, vm);
        server.register(this.tagsSiteSubscriber);
        break;
      }
      case 'prepublishTagsTypeInput': {
        if (this.prepublishingTagsVm !== null) {
          this.prepublishingTagsVm.onRawTextInput(strVal(event, 'text'));
        }
        break;
      }
      case 'prepublishTagsAddTag': {
        if (this.prepublishingTagsVm !== null) {
          this.prepublishingTagsVm.onTagAdded(strVal(event, 'tag'));
        }
        break;
      }
      case 'prepublishTagsRemoveTag': {
        if (this.prepublishingTagsVm !== null) {
          this.prepublishingTagsVm.onTagRemoved(strVal(event, 'tag'));
        }
        break;
      }
      case 'prepublishTagsBackspace': {
        if (this.prepublishingTagsVm !== null) {
          this.prepublishingTagsVm.onLastTagRemoved();
        }
        break;
      }
      case 'prepublishTagsToolbarBack': {
        this.handleTagsBackNavigation();
        break;
      }
      case 'prepublishDeviceBack': {
        if (this.prepublishingVm !== null) {
          this.prepublishingVm.onDeviceBackPressed();
        }
        break;
      }
      case 'prepublishDragDismiss': {
        if (this.prepublishingTagsVm !== null) {
          this.prepublishingTagsVm.onCleared();
        }
        if (this.prepublishingVm !== null) {
          this.prepublishingVm.onCloseClicked();
        }
        if (this.prepublishingHomeVm !== null) {
          this.prepublishingHomeVm.refreshSummary();
        }
        break;
      }
      case 'prepublishPublish': {
        if (this.prepublishingHomeVm !== null) {
          this.prepublishingHomeVm.onPublishClicked((): void => {
            this.post.status = 'publish';
            this.syncPostToServer();
            if (this.prepublishingVm !== null) {
              this.prepublishingVm.onCloseClicked();
            }
          });
        }
        break;
      }
      case 'syncPostToServer': {
        this.syncPostToServer();
        break;
      }
      case 'serverRespond': {
        server.respond(numVal(event, 'index', 0));
        break;
      }
      case 'serverRespondAll': {
        server.respondAll();
        break;
      }
      case 'serverConfigure': {
        server.configure(event);
        break;
      }
      case 'networkChanged': {
        server.setNetwork(boolVal(event, 'available', true));
        break;
      }
      case 'clockAdvance': {
        server.advance(numVal(event, 'ms', 0));
        break;
      }
      default:
        throw new Error(`Unsupported event: ${name}`);
    }
  }

  private syncPostToServer(): void {
    const server = this.server!;
    let targetSite = this.sitesById.get(this.post.localSiteId);
    if (targetSite === undefined) {
      targetSite = this.sitesById.get(this.defaultSiteId);
    }
    if (targetSite === undefined) {
      targetSite = new SiteModel();
    }
    server.updatePost(
      targetSite,
      this.post.remotePostId,
      this.post.categoryIdList,
      this.post.tagIdList,
      this.post.tagNameList,
      this.post.status,
      (res: WpRequestResult<number>): void => {
        this.isPostSynced = res.kind === 'Success';
      },
    );
  }

  snapshot(): Record<string, Object | null> {
    const taxonomyStore = this.taxonomyStore!;
    const allTerms = taxonomyStore.getAllTerms();
    const termsArr: Record<string, Object | null>[] = [];
    for (let i = 0; i < allTerms.length; i++) {
      const t = allTerms[i];
      const item: Record<string, Object | null> = {};
      item['localId'] = t.id;
      item['localSiteId'] = t.localSiteId;
      item['remoteTermId'] = t.remoteTermId;
      item['taxonomy'] = t.taxonomy;
      item['name'] = t.name;
      item['parentRemoteId'] = t.parentRemoteId;
      termsArr.push(item);
    }

    const taxStoreJson: Record<string, Object | null> = {};
    taxStoreJson['terms'] = termsArr;
    if (taxonomyStore.lastFetchError !== null) {
      const err: Record<string, Object | null> = {};
      err['type'] = taxonomyStore.lastFetchError.type;
      err['message'] = taxonomyStore.lastFetchError.message;
      taxStoreJson['lastFetchError'] = err;
    } else {
      taxStoreJson['lastFetchError'] = null;
    }
    if (taxonomyStore.lastDeleteError !== null) {
      const err: Record<string, Object | null> = {};
      err['type'] = taxonomyStore.lastDeleteError.type;
      err['message'] = taxonomyStore.lastDeleteError.message;
      taxStoreJson['lastDeleteError'] = err;
    } else {
      taxStoreJson['lastDeleteError'] = null;
    }

    const catsJson: Record<string, Object | null> = {};
    const catIds: number[] = [];
    const catNames: string[] = [];
    if (this.categoriesListVm !== null) {
      for (let i = 0; i < this.categoriesListVm.categories.length; i++) {
        catIds.push(this.categoriesListVm.categories[i].remoteTermId);
        catNames.push(this.categoriesListVm.categories[i].name);
      }
    }
    catsJson['status'] = this.categoriesListVm !== null ? this.categoriesListVm.status : 'IDLE';
    catsJson['categoryIds'] = catIds;
    catsJson['categoryNames'] = catNames;
    catsJson['detailActive'] = this.categoryDetailVm !== null;
    catsJson['deleteStatus'] = this.categoryDetailVm !== null ? this.categoryDetailVm.deleteStatus : 'IDLE';
    catsJson['deleteMessage'] = this.categoryDetailVm !== null ? this.categoryDetailVm.deleteMessage : null;

    const tagsSettingsJson: Record<string, Object | null> = {};
    const settingsTagIds: number[] = [];
    const settingsTagNames: string[] = [];
    if (this.tagsSettingsCtrl !== null) {
      for (let i = 0; i < this.tagsSettingsCtrl.tags.length; i++) {
        settingsTagIds.push(this.tagsSettingsCtrl.tags[i].remoteTermId);
        settingsTagNames.push(this.tagsSettingsCtrl.tags[i].name);
      }
    }
    tagsSettingsJson['isDeleting'] = this.tagsSettingsCtrl !== null ? this.tagsSettingsCtrl.isDeleting : false;
    tagsSettingsJson['tagIds'] = settingsTagIds;
    tagsSettingsJson['tagNames'] = settingsTagNames;
    tagsSettingsJson['lastError'] = this.tagsSettingsCtrl !== null ? this.tagsSettingsCtrl.lastError : null;

    let pickerJson: Record<string, Object | null> | null = null;
    if (this.termPickerVm !== null) {
      const st = this.termPickerVm.uiState;
      const itemsArr: Record<string, Object | null>[] = [];
      for (let i = 0; i < st.terms.length; i++) {
        const it = st.terms[i];
        const row: Record<string, Object | null> = {};
        row['id'] = it.id;
        row['name'] = it.name;
        row['level'] = it.level;
        row['isSelected'] = it.isSelected;
        itemsArr.push(row);
      }
      const parentsArr: Record<string, Object | null>[] = [];
      for (let i = 0; i < st.parentOptions.length; i++) {
        const opt = st.parentOptions[i];
        const prow: Record<string, Object | null> = {};
        prow['id'] = opt.id;
        prow['name'] = opt.name;
        parentsArr.push(prow);
      }
      pickerJson = {};
      pickerJson['isLoading'] = st.isLoading;
      pickerJson['isSearching'] = st.isSearching;
      pickerJson['isCreating'] = st.isCreating;
      pickerJson['showAddDialog'] = st.showAddDialog;
      pickerJson['parentOptions'] = parentsArr;
      pickerJson['error'] = st.error;
      pickerJson['searchQuery'] = st.searchQuery;
      pickerJson['hasChanges'] = st.hasChanges;
      pickerJson['selectedIds'] = this.termPickerVm.currentSelectedIds;
      pickerJson['terms'] = itemsArr;
    }

    let tagsScreenJson: Record<string, Object | null> | null = null;
    if (this.prepublishingTagsVm !== null) {
      tagsScreenJson = {};
      tagsScreenJson['selectedTags'] = this.prepublishingTagsVm.uiState.selectedTags.slice();
      tagsScreenJson['suggestions'] = this.prepublishingTagsVm.uiState.suggestions.slice();
      tagsScreenJson['currentFilter'] = this.prepublishingTagsVm.currentFilter;
      tagsScreenJson['wereTagsChanged'] = this.prepublishingTagsVm.wereTagsChanged();
    }

    const prepublishJson: Record<string, Object | null> = {};
    prepublishJson['currentScreen'] = (this.prepublishingVm !== null && this.prepublishingVm.currentScreen !== null)
      ? this.prepublishingVm.currentScreen
      : null;
    prepublishJson['homeTagsSummary'] = this.prepublishingHomeVm !== null ? this.prepublishingHomeVm.tagsSummary : null;
    prepublishJson['homeCategoriesSummary'] = this.prepublishingHomeVm !== null
      ? this.prepublishingHomeVm.categoriesSummary
      : null;
    prepublishJson['tagsScreen'] = tagsScreenJson;

    const postJson: Record<string, Object | null> = {};
    postJson['localPostId'] = this.post.localPostId;
    postJson['remotePostId'] = this.post.remotePostId;
    postJson['status'] = this.post.status;
    postJson['categoryIds'] = this.post.categoryIdList.slice();
    postJson['tagNames'] = this.post.tagNameList.slice();
    postJson['isSynced'] = this.isPostSynced;

    const out: Record<string, Object | null> = {};
    out['taxonomyStore'] = taxStoreJson;
    out['categoriesSettings'] = catsJson;
    out['tagsSettings'] = tagsSettingsJson;
    out['termPicker'] = pickerJson;
    out['prepublish'] = prepublishJson;
    out['post'] = postJson;
    return out;
  }

  effects(): Record<string, Object | null>[] {
    return this.log.rows.slice();
  }

  invokedMethods(): string[] {
    return this.trace.slice();
  }
}

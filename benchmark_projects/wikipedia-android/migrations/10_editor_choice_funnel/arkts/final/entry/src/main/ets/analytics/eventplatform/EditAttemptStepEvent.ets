/*
 * Port of analytics/eventplatform/EditAttemptStepEvent.kt (r/50610). kotlinx.serialization is replaced by toJson(),
 * which produces the same body the serializer sends.
 */
import { WikipediaApp } from '../../WikipediaApp';
import { WikiSite } from '../../dataclient/WikiSite';
import { PageTitle } from '../../page/PageTitle';

export class EditAttemptStepInteractionEvent {
  action: string;
  app_install_id: string;
  editing_session_id: string;
  editor_interface: string;
  integration: string;
  mw_version: string;
  platform: string;
  user_editcount: number;
  user_id: number;
  is_anon: boolean;
  user_is_temp: boolean;
  version: number;
  page_title: string;
  page_ns: number;
  revision_id: number | null;

  constructor(action: string, app_install_id: string, editing_session_id: string, editor_interface: string,
    integration: string, mw_version: string, platform: string, user_editcount: number, user_id: number, is_anon: boolean,
    user_is_temp: boolean, version: number, page_title: string, page_ns: number, revision_id: number | null = null) {
    this.action = action;
    this.app_install_id = app_install_id;
    this.editing_session_id = editing_session_id;
    this.editor_interface = editor_interface;
    this.integration = integration;
    this.mw_version = mw_version;
    this.platform = platform;
    this.user_editcount = user_editcount;
    this.user_id = user_id;
    this.is_anon = is_anon;
    this.user_is_temp = user_is_temp;
    this.version = version;
    this.page_title = page_title;
    this.page_ns = page_ns;
    this.revision_id = revision_id;
  }

  toJson(): Record<string, Object | null> {
    const json: Record<string, Object | null> = {
      'action': this.action, 'app_install_id': this.app_install_id, 'editing_session_id': this.editing_session_id,
      'editor_interface': this.editor_interface, 'integration': this.integration, 'mw_version': this.mw_version,
      'platform': this.platform, 'user_editcount': this.user_editcount, 'user_id': this.user_id, 'is_anon': this.is_anon,
      'user_is_temp': this.user_is_temp, 'version': this.version, 'page_title': this.page_title, 'page_ns': this.page_ns,
      'revision_id': this.revision_id
    };
    return json;
  }
}

export class EditAttemptStepEvent {
  static readonly INTERFACE_WIKITEXT: string = 'wikitext';
  static readonly INTERFACE_OTHER: string = 'other';
  static readonly STREAM_NAME: string = 'eventlogging_EditAttemptStep';
  private static readonly INTEGRATION_ID: string = 'app-android';
  private wiki: string;
  private event: EditAttemptStepInteractionEvent;

  constructor(wiki: string, event: EditAttemptStepInteractionEvent) {
    this.wiki = wiki;
    this.event = event;
  }

  toJson(): Record<string, Object | null> {
    const json: Record<string, Object | null> = { 'wiki': this.wiki, 'event': this.event.toJson() };
    return json;
  }

  static logInit(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT, editCount: number = -1): void {
    EditAttemptStepEvent.submitEditAttemptEvent('init', editorInterface, pageTitle, null, editCount);
  }

  static logSaveIntent(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT, editCount: number = -1): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveIntent', editorInterface, pageTitle, null, editCount);
  }

  static logSaveAttempt(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT, editCount: number = -1): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveAttempt', editorInterface, pageTitle, null, editCount);
  }

  static logSaveSuccess(pageTitle: PageTitle, revisionId: number, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT,
    editCount: number = -1): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveSuccess', editorInterface, pageTitle, revisionId, editCount);
  }

  static logSaveFailure(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT, editCount: number = -1): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveFailure', editorInterface, pageTitle, null, editCount);
  }

  static logAbort(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT, editCount: number = -1): void {
    EditAttemptStepEvent.submitEditAttemptEvent('abort', editorInterface, pageTitle, null, editCount);
  }

  private static submitEditAttemptEvent(action: string, editorInterface: string, pageTitle: PageTitle,
    revisionId: number | null = null, editCount: number = -1): void {
    const app = WikipediaApp.instance();
    const event = new EditAttemptStepEvent(pageTitle.wikiSite.dbName(), new EditAttemptStepInteractionEvent(
      action, app.appInstallID, '', editorInterface, EditAttemptStepEvent.INTEGRATION_ID, '', app.deviceType().toLowerCase(),
      editCount, EditAttemptStepEvent.getUserIdForWikiSite(pageTitle.wikiSite), !app.account.isLoggedIn(),
      app.account.isTemporaryAccount(), 1, pageTitle.prefixedText(), pageTitle.namespaceCode(), revisionId));
    app.eventPlatformClient.submit(EditAttemptStepEvent.STREAM_NAME, event.toJson());
  }

  private static getUserIdForWikiSite(wikiSite: WikiSite): number {
    const account = WikipediaApp.instance().account;
    return account.isLoggedIn() ? account.userIdForWiki(wikiSite.authority()) : 0;
  }
}

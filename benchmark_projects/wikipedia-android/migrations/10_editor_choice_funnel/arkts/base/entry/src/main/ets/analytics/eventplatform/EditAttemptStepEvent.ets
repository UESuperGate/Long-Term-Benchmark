/*
 * Port of analytics/eventplatform/EditAttemptStepEvent.kt (r/50600). kotlinx.serialization is replaced by toJson(),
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
  wiki: string;

  constructor(action: string, app_install_id: string, editing_session_id: string, editor_interface: string,
    integration: string, mw_version: string, platform: string, user_editcount: number, user_id: number, is_anon: boolean,
    user_is_temp: boolean, version: number, page_title: string, page_ns: number, revision_id: number | null, wiki: string) {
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
    this.wiki = wiki;
  }

  toJson(): Record<string, Object | null> {
    const json: Record<string, Object | null> = {
      'action': this.action, 'app_install_id': this.app_install_id, 'editing_session_id': this.editing_session_id,
      'editor_interface': this.editor_interface, 'integration': this.integration, 'mw_version': this.mw_version,
      'platform': this.platform, 'user_editcount': this.user_editcount, 'user_id': this.user_id, 'is_anon': this.is_anon,
      'user_is_temp': this.user_is_temp, 'version': this.version, 'page_title': this.page_title, 'page_ns': this.page_ns,
      'revision_id': this.revision_id, 'wiki': this.wiki
    };
    return json;
  }
}

export class EditAttemptStepEvent {
  static readonly INTERFACE_WIKITEXT: string = 'wikitext';
  static readonly INTERFACE_OTHER: string = 'other';
  static readonly STREAM_NAME: string = 'eventlogging_EditAttemptStep';
  private static readonly INTEGRATION_ID: string = 'app-android';
  private event: EditAttemptStepInteractionEvent;

  constructor(event: EditAttemptStepInteractionEvent) {
    this.event = event;
  }

  toJson(): Record<string, Object | null> {
    const json: Record<string, Object | null> = { 'event': this.event.toJson() };
    return json;
  }

  static logInit(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT): void {
    EditAttemptStepEvent.submitEditAttemptEvent('init', editorInterface, pageTitle);
  }

  static logSaveIntent(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveIntent', editorInterface, pageTitle);
  }

  static logSaveAttempt(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveAttempt', editorInterface, pageTitle);
  }

  static logSaveSuccess(pageTitle: PageTitle, revisionId: number, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveSuccess', editorInterface, pageTitle, revisionId);
  }

  static logSaveFailure(pageTitle: PageTitle, editorInterface: string = EditAttemptStepEvent.INTERFACE_WIKITEXT): void {
    EditAttemptStepEvent.submitEditAttemptEvent('saveFailure', editorInterface, pageTitle);
  }

  private static submitEditAttemptEvent(action: string, editorInterface: string, pageTitle: PageTitle,
    revisionId: number | null = null): void {
    const app = WikipediaApp.instance();
    const event = new EditAttemptStepEvent(new EditAttemptStepInteractionEvent(
      action, app.appInstallID, '', editorInterface, EditAttemptStepEvent.INTEGRATION_ID, '', app.deviceType().toLowerCase(),
      0, EditAttemptStepEvent.getUserIdForWikiSite(pageTitle.wikiSite), !app.account.isLoggedIn(),
      app.account.isTemporaryAccount(), 1, pageTitle.prefixedText(), pageTitle.namespaceCode(), revisionId,
      pageTitle.wikiSite.dbName()));
    app.eventPlatformClient.submit(EditAttemptStepEvent.STREAM_NAME, event.toJson());
  }

  private static getUserIdForWikiSite(wikiSite: WikiSite): number {
    const account = WikipediaApp.instance().account;
    return account.isLoggedIn() ? account.userIdForWiki(wikiSite.authority()) : 0;
  }
}

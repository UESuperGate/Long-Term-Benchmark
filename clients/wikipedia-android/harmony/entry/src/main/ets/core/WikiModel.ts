import { AuthChallenge } from './Authentication';
import { DescriptionDraft } from './Descriptions';
import { DonationReminderConfig } from './Donate';
import { PageImageRecord } from './PageImages';
// Wikipedia Android source boundary: r/50566-r-2026-02-04 / 6a085362ecf7.
// See provenance/source-map.json for the Android behavior and remaining gaps.
import { languageCodes, languageParents } from './LanguageData';
import { FeedPreference } from './Feed';
export interface PageRef { language: string; title: string; }
export interface Article extends PageRef {
  pageId: number; description: string; thumbnail: string; revision: number; namespace?: number; coordinates?: Coordinate[]; displayTitle?:string;
}
export interface Coordinate { lat:number; lon:number; primary?:boolean; globe?:string; }
export interface ReadingList { id: number; title: string; description: string; modified: number; remoteId?:number; dirty?:boolean; }
export interface SavedPage { listId: number; page: Article; added: number; modified: number; offline: boolean; remoteId?:number; downloadRequested?:boolean; }
export interface SyncDeletion { listId:number; entryId:number; }
export interface ReadingSync { enabled:boolean; owner:string; language:string; cursor:string; setupPending:boolean; deletedLists:number[]; deletedEntries:SyncDeletion[]; requestSequence?:number; attemptSequence?:number; attemptInProgress?:boolean; teardownPending?:boolean; signedOut?:boolean; }
export interface HistoryPage { page: Article; visited: number; scrollY?: number; timeSpentSec?: number; source?: number; }
export interface BrowserTab { id: number; stack: Article[]; position: number; }
export interface Draft { page: PageRef; text: string; baseRevision: number; summary: string; modified: number; section?: string; }
export interface TalkDraft { page: PageRef; commentId: string; subject: string; text: string; modified: number; }
export interface TalkTemplate { id: number; type: number; order: number; title: string; subject: string; message: string; }
export interface Settings { language: string; theme: string; textScale: number; downloadSaved: boolean; downloadWifiOnly?: boolean; offlineQuotaMb?: number; linkPreviews?:boolean; appLanguages?:string[]; fontFamily?:string; dimImages?:boolean; collapseTables?:boolean; loadImages?:boolean; readingFocus?:boolean; notificationExcludedWikis?:string[];notificationExcludedTypes?:string[]; }
export interface LibraryState {
  descriptionDrafts?:DescriptionDraft[];
  onboardingComplete?:boolean;
  schema: number; nextListId: number; lists: ReadingList[]; saved: SavedPage[];
  history: HistoryPage[]; drafts: Draft[]; settings: Settings;
  pageReadingSeconds?: Record<string,number>;
  tabs: BrowserTab[]; activeTab: number; nextTabId: number;
  talkSeen?: string[]; talkSort?: number;
  talkDrafts?: TalkDraft[];
  talkTemplates?: TalkTemplate[]; nextTalkTemplateId?: number;
  watchFilters?: WatchFilters;
  contributionExcludedNamespaces?:number[];
  feedPreferences?: FeedPreference[];
  readingListSort?: number; readingPageSort?: number;
  readingSync?: ReadingSync;
  readingSyncGeneration?: number;
  pageImages?: PageImageRecord[];
  donationReminderConfig?: DonationReminderConfig;
}
export interface StateStorage { read(): Promise<string>; write(value: string): Promise<void>; }
export interface DocumentStorage { read(key: string): Promise<string>; write(key: string, value: string): Promise<void>; remove(key: string): Promise<void>; }
export interface HttpReply { status: number; body: string; location?: string; date?: string; }
export interface HttpTransport { request(url: string, method: string, body: string, language?: string): Promise<HttpReply>; clearSession(): Promise<void>; }
export interface LanguageCount { language:string; count:number; }
export interface SearchBatch { pages: Article[]; continuation: number | null; languageCounts?:LanguageCount[]; }
export interface WikiSection { index: string; line: string; anchor: string; level: string; }
export interface PageImage { source: string; width: number; height: number; }
export interface PageSummary { title: string; displayTitle: string; description: string; extract: string; thumbnail: PageImage | null; originalImage: PageImage | null; timestamp: string; namespace: number; type: string; coordinates?:Coordinate; wikibaseItem?:string;descriptionSource?:string; contentDirection?:'rtl'|'ltr'; }
export interface MediaSource { src: string; scale: string; }
export interface MediaItem { title: string; type: string; caption: string; showInGallery: boolean; sources: MediaSource[]; section: number; }
export interface MediaDerivative { src: string; type: string; width: number; }
// Commons TimedText / videoinfo timedtext entries (WebVTT tracks).
export interface TimedTextTrack { src: string; kind: string; srclang: string; label: string; }
export interface MediaDetails { title: string; url: string; thumbnail: string; descriptionUrl: string; mime: string; width: number; height: number; artist: string; credit: string; license: string; licenseUrl: string; description: string; attributionRequired: boolean; derivatives?: MediaDerivative[]; sizeBytes?:number; sha1?:string; timedText?: TimedTextTrack[]; }
export interface ArticleDocument { page: Article; html: string; sections: WikiSection[]; format?: string; summary?: PageSummary; media?: MediaItem[]; }
export interface WikiUser { name: string; id: number; groups: string[]; anonymous: boolean; }
export interface LoginOutcome { status: string; username: string; message: string; token: string; requests: string; challenge?:AuthChallenge; }
export interface Revision { userid?:number;anon?:boolean;userhidden?:boolean; revid: number; parentid?: number; size?: number; user: string; timestamp: string; comment: string; }
export interface RevisionBatch { items: Revision[]; continuation: string; }
export interface ActivityItem extends Revision { title: string; ns: number; type?: string; old_revid?: number; oldlen?: number; newlen?: number; sizediff?: number; parsedcomment?: string; minor?: boolean; bot?: boolean; anon?: boolean; tags?: string[]; logid?:number; logtype?:string; logaction?:string; logdisplay?:string; }
export interface ActivityBatch { items: ActivityItem[]; continuation: string; }
export interface ContributorStats {name:string;edits:number;registration:string;project:string;}
export interface WatchFilters { allRevisions: boolean; seen: string; bots: string; minor: string; users: string; types: string[]; }
export interface WatchStatus { watched: boolean; expiry: string; }
export interface DiffRange { start: number; length: number; type: number; }
export interface DiffItem { type: number; lineNumber: number; text: string; highlightRanges: DiffRange[]; }
export interface DiffSegment { text: string; kind: string; }
export interface TalkItem { type: string; level: number; id: string; name: string; html: string; author: string; timestamp: string; headingLevel: number; placeholderHeading: boolean; replies: TalkItem[]; othercontent: string; }
export interface TalkPage { page: PageRef; items: TalkItem[]; }
export interface LanguageLink { lang: string; title: string; autonym: string; }
export interface EditSource { text: string; revision: number; timestamp: string; }
export interface EditOutcome { revision: number; title: string; }

export function validLanguage(value: string): string {
  const language = value.trim().toLowerCase();
  if (!languageCodes.includes(language) && !Object.keys(languageParents).includes(language) && !Object.values(languageParents).includes(language) && !['no', 'be-x-old', 'be-tarask', 'yue', 'zh-yue', 'test'].includes(language)) throw new Error('Invalid Wikipedia language code');
  return language;
}
export function languageHost(value: string): string {
  const language = validLanguage(value);
  return languageParents[language] || ({ nb: 'no', 'be-x-old': 'be-tarask', yue: 'zh-yue' } as Record<string, string>)[language] || language;
}
export function normalizedTitle(value: string): string {
  const title = value.replace(/_/g, ' ').trim();
  if (!title || title.length > 512 || /[\u0000-\u001f]/.test(title)) throw new Error('Invalid article title');
  return title;
}
export function pageKey(page: PageRef): string { return validLanguage(page.language) + ':' + normalizedTitle(page.title); }
export function titleSort(value: string): string { return value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); }
export function htmlText(value: string): string { return value.replace(/<[^>]*>/g, '').replace(/&amp;/g, '&').replace(/&quot;/g, '"').replace(/&#39;/g, "'"); }
// A display label is never an article identifier. Keep pageKey/API routing on title.
export function articleDisplayTitle(page:Article):string {return htmlText(page.displayTitle || page.title.replace(/_/g,' '));}
export function escapeHtml(value: string): string { return value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;'); }

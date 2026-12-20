// Wikipedia Android ArticleEditDetailsFragment/ViewModel, pinned 6a085362 (Apache-2.0).
import { PageRef, Revision, WikiUser, languageHost, normalizedTitle } from './WikiModel';

export interface RevisionContext {
  page:PageRef; revision:Revision; latest:number; user:WikiUser; rights:string[]; watched:boolean;
}
export function canThank(context:RevisionContext):boolean {
  return !context.user.anonymous && !!context.revision.user && context.revision.user!==context.user.name && (context.revision.userid||0)>0 && context.revision.anon!==true && context.revision.userhidden!==true;
}
export function canUndo(context:RevisionContext):boolean {
  return !context.user.anonymous && (context.revision.parentid || 0)>0;
}
export function canRollback(context:RevisionContext):boolean {
  return !context.user.anonymous && context.rights.includes('rollback') && context.latest===context.revision.revid && !!context.revision.user && context.revision.userhidden!==true;
}
export function validRevision(value:number):void {
  if(!Number.isSafeInteger(value)||value<=0)throw new Error('Invalid revision');
}

export function revisionUrl(page:PageRef,to:number,from:number):string {
  validRevision(to);if(!Number.isSafeInteger(from)||from<0)throw new Error('Invalid revision');
  return 'https://'+languageHost(page.language)+'.wikipedia.org/w/index.php?title='+encodeURIComponent(normalizedTitle(page.title))+'&diff='+to+'&oldid='+from+'&variant='+encodeURIComponent(page.language);
}

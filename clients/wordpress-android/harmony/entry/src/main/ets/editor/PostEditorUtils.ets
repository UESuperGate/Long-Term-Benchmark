import { SiteRecord } from '../persistence/model/SiteRecord';

export const GUTENBERG_BLOCK_START: string = '<!-- wp:';

export function contentContainsGutenbergBlocks(postContent: string | undefined): boolean {
  return postContent !== undefined && postContent.indexOf(GUTENBERG_BLOCK_START) >= 0;
}

/** PostUtils.java:416-425 */
export function shouldShowGutenbergEditor(isNewPost: boolean, postContent: string,
  site: SiteRecord | null | undefined): boolean {
  if (isNewPost || postContent.length === 0) {
    return isBlockEditorDefaultForNewPost(site ?? null);
  }
  return contentContainsGutenbergBlocks(postContent);
}

/** SiteUtils.java:213-222 (legacy mobile editor field not modeled on Harmony — default true when unset). */
export function isBlockEditorDefaultForNewPost(_site: SiteRecord | null): boolean {
  return true;
}

/** PostUtils.java:199 — trim title/content/excerpt; at least one non-empty field is publishable. */
export function isPublishable(title: string, content: string, excerpt: string): boolean {
  return title.trim().length > 0 || content.trim().length > 0 || excerpt.trim().length > 0;
}
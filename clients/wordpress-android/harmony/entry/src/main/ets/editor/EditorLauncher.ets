import { SiteRecord } from '../persistence/model/SiteRecord';
import { wordPressRdbStore } from '../persistence/WordPressRdbStore';
import { GutenbergKitFeatureChecker, GutenbergKitFeatureState } from './GutenbergKitFeatureChecker';
import { shouldShowGutenbergEditor } from './PostEditorUtils';

export type EditorRouteName = 'GutenbergKitPage' | 'EditPostPage';

export interface EditorLauncherParams {
  siteLocalId?: number;
  postLocalId?: number;
  postContent?: string;
  isNewPost?: boolean;
  isLocalDraft?: boolean;
}

export class EditorLauncher {
  /** EditorLauncher.kt:95-114 */
  static async resolveEditorRoute(params: EditorLauncherParams): Promise<EditorRouteName> {
    let site: SiteRecord | undefined = undefined;
    if (params.siteLocalId !== undefined) {
      site = await wordPressRdbStore.getSiteByLocalId(params.siteLocalId);
    }
  const featureState: GutenbergKitFeatureState =
      await GutenbergKitFeatureChecker.getFeatureState(site?.url);
    if (!GutenbergKitFeatureChecker.isGutenbergKitEnabled(featureState)) {
      return 'EditPostPage';
    }
    if (site === undefined) {
      return 'GutenbergKitPage';
    }
    const isNewPost = params.isNewPost === true || params.isLocalDraft === true || params.postLocalId === undefined;
    let content = params.postContent ?? '';
    if (params.postLocalId !== undefined) {
      const summary = await wordPressRdbStore.getLocalPostById(params.postLocalId);
      if (summary !== null && content.length === 0) {
        content = '';
      }
    }
    return shouldShowGutenbergEditor(isNewPost, content, site) ? 'GutenbergKitPage' : 'EditPostPage';
  }
}
/* The view-intent filters of the app manifest (module.json5 skills, r/50610): which ability receives a link. */
import { Uri } from './util/Uri';

export class AppManifest {
  static readonly MAIN_ACTIVITY: string = 'MainActivity';
  static readonly PAGE_ACTIVITY: string = 'PageActivity';

  /** The ability whose skills match a view intent for `uri`. */
  static activityForViewIntent(uri: Uri): string {
    const scheme = uri.scheme;
    if (scheme === 'wikipedia') {
      return AppManifest.MAIN_ACTIVITY;
    }
    if (scheme === 'http' || scheme === 'https') {
      return AppManifest.PAGE_ACTIVITY;
    }
    return AppManifest.PAGE_ACTIVITY;
  }
}

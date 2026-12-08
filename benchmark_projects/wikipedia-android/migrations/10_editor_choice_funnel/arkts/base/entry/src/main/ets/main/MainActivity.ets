/*
 * Port of main/MainActivity.kt (r/50600), reduced to intent handling: the launcher ability receives wikipedia:// links
 * (see AppManifest) and passes them on to PageActivity.
 */
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { WikiSite } from '../dataclient/WikiSite';
import { HostedActivity } from '../sdk/Sdk';
import { Intent, Uri } from '../util/Uri';

export type StartPageActivity = (intent: Intent) => void;

export class MainActivity implements HostedActivity {
  private startPageActivity: StartPageActivity;

  constructor(startPageActivity: StartPageActivity) {
    this.startPageActivity = startPageActivity;
  }

  activityName(): string {
    return 'MainActivity';
  }

  onCreate(intent: Intent): void {
    this.handleIntent(intent);
  }

  private handleIntent(intent: Intent): void {
    if (intent.action === Intent.ACTION_MAIN && intent.categories.includes(Intent.CATEGORY_LAUNCHER)) {
      TestKitchenAdapter.client().getInstrument('apps-open').submitInteraction('app_open', 'app_icon');
    }
    if (Intent.ACTION_VIEW === intent.action && intent.data !== null) {
      // TODO: handle special cases of non-article content, e.g. shared reading lists.
      const it: Uri = intent.data;
      if ((it.authority ?? '').endsWith(WikiSite.BASE_DOMAIN)) {
        // Pass it right along to PageActivity
        const uri = Uri.parse(it.toString().replace('wikipedia://', WikiSite.DEFAULT_SCHEME + '://'));
        this.startPageActivity(new Intent(Intent.ACTION_VIEW, uri));
      }
    }
  }

  onBackPressed(): void {
  }
}

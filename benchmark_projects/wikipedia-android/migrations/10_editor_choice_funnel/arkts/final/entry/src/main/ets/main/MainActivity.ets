/*
 * Port of main/MainActivity.kt (r/50610), reduced to intent handling: since r/50610 the launcher ability no longer
 * receives view links (see AppManifest).
 */
import { TestKitchenAdapter } from '../analytics/testkitchen/TestKitchenAdapter';
import { HostedActivity } from '../sdk/Sdk';
import { Intent } from '../util/Uri';

export class MainActivity implements HostedActivity {
  activityName(): string {
    return 'MainActivity';
  }

  onCreate(intent: Intent): void {
    if (intent.action === Intent.ACTION_MAIN && intent.categories.includes(Intent.CATEGORY_LAUNCHER)) {
      TestKitchenAdapter.client().getInstrument('apps-open').submitInteraction('app_open', 'app_icon');
    }
  }

  onNewIntent(intent: Intent): void {
  }

  onBackPressed(): void {
  }
}

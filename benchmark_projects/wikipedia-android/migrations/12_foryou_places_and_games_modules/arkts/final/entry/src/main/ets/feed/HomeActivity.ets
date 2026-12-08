import { HostedActivity } from '../sdk/Sdk';
import { WikipediaApp } from '../WikipediaApp';
import { HomeFragment } from './HomeFragment';

export class HomeActivity implements HostedActivity {
  private resumed: boolean = false;
  private finishing: boolean = false;

  readonly homeFragment: HomeFragment = new HomeFragment();

  activityName(): string {
    return 'HomeActivity';
  }

  isResumed(): boolean {
    return this.resumed;
  }

  isFinishing(): boolean {
    return this.finishing;
  }

  onCreate(): void {
    this.homeFragment.onStart();
  }

  onResume(): void {
    this.resumed = true;
    this.homeFragment.onResume();
  }

  onPause(): void {
    this.resumed = false;
    this.homeFragment.onPause();
  }

  onBackPressed(): void {
    this.finishing = true;
    WikipediaApp.getInstance().activities.finish(this);
  }

  onDestroy(): void {
    this.homeFragment.onDestroy();
  }
}

import { WikipediaApp } from '../WikipediaApp';
import { HostedActivity } from '../sdk/Sdk';

export class MainActivity implements HostedActivity {
  private resumed: boolean = false;
  private finishing: boolean = false;

  activityName(): string {
    return 'MainActivity';
  }

  isResumed(): boolean {
    return this.resumed;
  }

  isFinishing(): boolean {
    return this.finishing;
  }

  isChangingConfigurations(): boolean {
    return false;
  }

  onResume(): void {
    this.resumed = true;
  }

  onPause(): void {
    this.resumed = false;
  }

  onBackPressed(): void {
    this.finishing = true;
    WikipediaApp.instance().activities.finish(this);
  }

  onDestroy(): void {}
}

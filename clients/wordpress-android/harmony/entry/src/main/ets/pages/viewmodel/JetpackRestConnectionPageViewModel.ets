import { JetpackRestConnectionRunner, RestStepResult } from '../../plugins/jetpack/JetpackRestConnectionRunner';
import { JetpackSiteSnapshot, resolveSiteFromParams, SiteRouteParams } from '../../sites/repository/SiteRepository';
import { AccountSessionStore } from '../../persistence/AccountSessionStore';

export type JetpackStepStatus = 'notStarted' | 'inProgress' | 'completed' | 'failed';

@ObservedV2
export class JetpackRestConnectionPageViewModel {
  @Trace statuses: JetpackStepStatus[] = ['notStarted', 'notStarted', 'notStarted', 'notStarted', 'notStarted'];
  @Trace current: number = -1;
  @Trace button: string = 'start';
  @Trace errorMessage: Resource = $r('app.string.jetpack_rest_connection_error_login_wpcom');
  private site: JetpackSiteSnapshot | undefined = undefined;
  private runner: JetpackRestConnectionRunner | undefined = undefined;
  private running: boolean = false;

  bindSite(params?: SiteRouteParams): void {
    this.site = resolveSiteFromParams(params);
    if (this.site !== undefined) {
      this.runner = new JetpackRestConnectionRunner(this.site);
    }
  }

  start(): void {
    const failed: number = this.statuses.indexOf('failed');
    this.current = failed >= 0 ? failed : 0;
    const next: JetpackStepStatus[] = [...this.statuses];
    next[this.current] = 'inProgress';
    this.statuses = next;
    this.button = '';
    this.runCurrentStep();
  }

  loginVerified(): void {
    this.advanceFromLogin();
  }

  loginReturnedWithoutVerifiedToken(): void {
    const next: JetpackStepStatus[] = [...this.statuses];
    next[0] = 'failed';
    this.statuses = next;
    this.errorMessage = $r('app.string.jetpack_rest_connection_error_login_wpcom');
    this.button = 'retry';
    this.running = false;
  }

  active(): boolean {
    return this.current >= 0 && this.statuses[this.current] === 'inProgress';
  }

  private async runCurrentStep(): Promise<void> {
    if (this.running || this.runner === undefined || this.current < 0) {
      return;
    }
    this.running = true;
    await AccountSessionStore.hydrate();
    let result: RestStepResult = 'failed';
    if (this.current === 0) {
      result = await this.runner.runLoginStep();
      if (result === 'retry_login') {
        this.running = false;
        return;
      }
    } else if (this.current === 1) {
      result = await this.runner.runInstallStep();
    } else if (this.current === 2) {
      result = await this.runner.runConnectSiteStep();
      if (result === 'retry_login') {
        const next: JetpackStepStatus[] = [...this.statuses];
        next[0] = 'notStarted';
        next[1] = 'notStarted';
        next[2] = 'notStarted';
        next[3] = 'notStarted';
        next[4] = 'notStarted';
        this.statuses = next;
        this.current = 0;
        this.running = false;
        this.button = 'start';
        return;
      }
    } else if (this.current === 3) {
      result = await this.runner.runConnectUserStep();
    } else if (this.current === 4) {
      result = await this.runner.runFinalizeStep();
    }
    const next: JetpackStepStatus[] = [...this.statuses];
    next[this.current] = result === 'completed' ? 'completed' : 'failed';
    this.statuses = next;
    if (result === 'completed') {
      if (this.current < this.statuses.length - 1) {
        this.current += 1;
        next[this.current] = 'inProgress';
        this.statuses = next;
        this.running = false;
        await this.runCurrentStep();
        return;
      }
      this.button = 'done';
    } else {
      this.button = 'retry';
    }
    this.running = false;
  }

  private advanceFromLogin(): void {
    const next: JetpackStepStatus[] = [...this.statuses];
    next[0] = 'completed';
    if (this.current <= 0) {
      this.current = 1;
      next[1] = 'inProgress';
    }
    this.statuses = next;
    this.runCurrentStep();
  }
}
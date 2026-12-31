const LOADING_TEXT_ANIMATION_DELAY_MS: number = 2000;
const FADE_DURATION_MS: number = 200;

const LOADING_TEXT_RESOURCES: Resource[] = [
  $r('app.string.new_site_creation_creating_site_loading_1'),
  $r('app.string.new_site_creation_creating_site_loading_2'),
  $r('app.string.new_site_creation_creating_site_loading_3'),
  $r('app.string.new_site_creation_creating_site_loading_4')
];

export type SiteCreationProgressErrorKind = 'connection' | 'generic' | 'cart';

/**
 * Port of SiteCreationProgressViewModel. The shell should own an instance and call start() with wizard state
 * once site-creation data is wired; until then the page starts the loading animation on appear.
 */
@ObservedV2
export class SiteCreationProgressPageViewModel {
  @Trace progressVisible: boolean = true;
  @Trace errorVisible: boolean = false;
  @Trace loadingText: Resource = LOADING_TEXT_RESOURCES[0];
  @Trace progressTextOpacity: number = 1;
  @Trace errorKind: SiteCreationProgressErrorKind = 'generic';

  private loadingIndex: number = 0;
  private rotationTimer: number = -1;
  private fadeTimeout: number = -1;

  start(shouldRunService: boolean = false): void {
    if (shouldRunService) {
      // Host sets true once SiteCreationService / cart layer is connected.
      this.showError('generic');
      return;
    }
    this.showLoading();
    this.runLoadingTextRotation();
  }

  stop(): void {
    this.clearTimers();
  }

  retry(): void {
    // TODO(data-layer): restart SiteCreationService with serviceStateForRetry or recreate cart.
    this.showLoading();
    this.runLoadingTextRotation();
  }

  onHelpClicked(): void {
    // Host opens HelpActivity / Support with Origin.SITE_CREATION_CREATING.
  }

  onCancelWizardClicked(): void {
    // Host calls SiteCreationMainVM.onWizardCancelled().
  }

  errorTitle(): Resource {
    if (this.errorKind === 'connection') {
      return $r('app.string.no_network_message');
    }
    return $r('app.string.site_creation_error_generic_title');
  }

  errorSubtitle(): Resource | undefined {
    if (this.errorKind === 'connection') {
      return undefined;
    }
    if (this.errorKind === 'cart') {
      return $r('app.string.site_creation_error_cart_subtitle');
    }
    return $r('app.string.site_creation_error_generic_subtitle');
  }

  showContactSupport(): boolean {
    return this.errorKind !== 'connection';
  }

  showCancelWizardButton(): boolean {
    return true;
  }

  /** For integration / preview without the service; not used in the default mock flow. */
  showError(kind: SiteCreationProgressErrorKind): void {
    this.clearTimers();
    this.errorKind = kind;
    this.progressVisible = false;
    this.errorVisible = true;
  }

  private showLoading(): void {
    this.errorVisible = false;
    this.progressVisible = true;
    this.loadingIndex = 0;
    this.loadingText = LOADING_TEXT_RESOURCES[0];
    this.progressTextOpacity = 1;
  }

  private runLoadingTextRotation(): void {
    this.clearTimers();
    this.rotationTimer = setInterval(() => {
      const nextIndex: number = (this.loadingIndex + 1) % LOADING_TEXT_RESOURCES.length;
      this.applyLoadingText(nextIndex, true);
    }, LOADING_TEXT_ANIMATION_DELAY_MS);
  }

  private applyLoadingText(index: number, animate: boolean): void {
    this.loadingIndex = index;
    const nextText: Resource = LOADING_TEXT_RESOURCES[index];
    if (!animate) {
      this.loadingText = nextText;
      this.progressTextOpacity = 1;
      return;
    }
    this.progressTextOpacity = 0;
    if (this.fadeTimeout >= 0) {
      clearTimeout(this.fadeTimeout);
    }
    this.fadeTimeout = setTimeout(() => {
      this.loadingText = nextText;
      this.progressTextOpacity = 1;
      this.fadeTimeout = -1;
    }, FADE_DURATION_MS);
  }

  private clearTimers(): void {
    if (this.rotationTimer >= 0) {
      clearInterval(this.rotationTimer);
      this.rotationTimer = -1;
    }
    if (this.fadeTimeout >= 0) {
      clearTimeout(this.fadeTimeout);
      this.fadeTimeout = -1;
    }
  }
}
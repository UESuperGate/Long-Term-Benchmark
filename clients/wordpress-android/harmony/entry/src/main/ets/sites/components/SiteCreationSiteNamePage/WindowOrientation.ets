/**
 * Tracks phone landscape for layout picker headers (SiteCreation orientation helper).
 */
export class WindowOrientation {
  phoneLandscape: boolean = false;

  start(_uiContext: UIContext): void {
    // TODO(data-layer): subscribe to display orientation changes
    this.phoneLandscape = false;
  }

  stop(): void {
  }
}
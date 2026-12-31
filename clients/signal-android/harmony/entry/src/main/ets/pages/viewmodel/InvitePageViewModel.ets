@ObservedV2
export class InvitePageViewModel {
  @Trace inviteText: string = ''
  private initialized: boolean = false

  setInitialText(text: string): void {
    if (!this.initialized) {
      this.inviteText = text
      this.initialized = true
    }
  }

  updateText(text: string): void {
    this.inviteText = text
  }

  share(): void {
    // UNWIRED: InviteFragment.kt:36 — platform share chooser integration is pending.
  }
}

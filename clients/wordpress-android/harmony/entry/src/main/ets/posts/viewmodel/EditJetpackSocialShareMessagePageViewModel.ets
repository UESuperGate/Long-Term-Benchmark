@ObservedV2
export class EditJetpackSocialShareMessagePageViewModel {
  @Trace message: string = ''

  start(message: string): void {
    this.message = message
  }

  update(message: string): void {
    this.message = message.slice(0, 255)
  }

  result(): string {
    return this.message.trim()
  }
}

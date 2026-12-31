@ObservedV2
export class SubscribersAddPageViewModel {
  @Trace entry: string = ''

  emails(): string[] {
    return this.entry.split(',').map((value: string) => value.trim()).filter((value: string) => value.length > 0)
  }

  isValid(): boolean {
    if (this.entry.length === 0) return false
    // Android validates each non-empty comma-separated item using Patterns.EMAIL_ADDRESS.
    return this.emails().every((email: string) => /^[a-zA-Z0-9+._%\-]{1,256}@[a-zA-Z0-9][a-zA-Z0-9\-]*(\.[a-zA-Z0-9][a-zA-Z0-9\-]*)+$/.test(email))
  }
}

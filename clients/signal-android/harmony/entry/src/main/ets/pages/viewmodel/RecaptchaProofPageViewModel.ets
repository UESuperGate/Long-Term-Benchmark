@ObservedV2
export class RecaptchaProofPageViewModel {
  @Trace url: string = 'https://signalcaptchas.org/challenge/generate.html'

  receiveToken(_token: string): void {
    // TODO(data-layer): submit the token with the stored challenge, then retry rate-limited messages.
    // Never report success until the challenge service confirms its result.
  }
}

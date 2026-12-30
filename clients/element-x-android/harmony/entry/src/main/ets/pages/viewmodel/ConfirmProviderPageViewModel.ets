import { ConfirmProviderParams } from '../model/ConfirmProviderPage/ConfirmProviderState'

@ObservedV2
export class ConfirmProviderPageViewModel {
  @Trace input: string = 'matrix.org'
  @Trace isAccountCreation: boolean = false
  @Trace loading: boolean = false
  @Trace errorKind: string = ''
  @Trace showElementPro: boolean = false
  private suggestions: string[] = ['matrix.org']

  load(params?: ConfirmProviderParams): void {
    // TODO(data-layer): account provider defaults and history come from AccountProviderDataSource and AppPreferencesStore.
    this.input = params?.accountProviderInput ?? 'matrix.org'
    this.isAccountCreation = params?.isAccountCreation ?? false
    this.suggestions = params?.suggestions ?? ['matrix.org']
    this.errorKind = params?.validationError === 'elementPro' ? '' : (params?.validationError ?? '')
    this.showElementPro = params?.validationError === 'elementPro'
  }

  changeInput(input: string): void { this.input = input }
  suggestionSuffix(): string {
    const prefix = this.input.trim()
    if (prefix.length === 0) return ''
    const candidate = this.suggestions.find((item: string) => item.length > prefix.length &&
      item.toLowerCase().startsWith(prefix.toLowerCase()))
    if (!candidate || !candidate.toLowerCase().startsWith(this.input.toLowerCase()) ||
      candidate.length <= this.input.length) return ''
    return candidate ? candidate.substring(this.input.length) : ''
  }
  submittedProvider(): string { return (this.input + this.suggestionSuffix()).trim() }
  canSubmit(): boolean { return this.submittedProvider().length > 0 && !this.loading && !this.errorKind }
  clearError(): void {
    this.errorKind = ''
    this.showElementPro = false
  }
}

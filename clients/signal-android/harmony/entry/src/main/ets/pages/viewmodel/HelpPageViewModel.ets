export class HelpPageViewModel {
  problemText: string = ''
  categoryIndex: number = 0
  includeDebugLog: boolean = true
  showValidationErrors: boolean = false

  setProblemText(text: string): void {
    this.problemText = text
  }

  setCategoryIndex(index: number): void {
    this.categoryIndex = index
  }

  toggleDebugLog(checked: boolean): void {
    this.includeDebugLog = checked
  }

  validate(): boolean {
    this.showValidationErrors = true
  return this.problemText.trim().length >= 10 && this.categoryIndex >= 0
  }
}
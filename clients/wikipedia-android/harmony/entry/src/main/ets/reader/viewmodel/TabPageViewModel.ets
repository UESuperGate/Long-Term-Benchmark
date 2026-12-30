import { mainShell } from '../../launch/MainShell'
import { ArticleInput } from '../model/PagePage/Article'
import { TabInput } from '../model/TabPage/TabInput'

@ObservedV2
export class TabPageViewModel {
  @Trace tabs: ArticleInput[] = []
  @Trace undoVisible: boolean = false
  @Trace closedTitle: string = ''
  fromPage: boolean = false
  changed: boolean = false
  private removed: ArticleInput[] = []
  private position: number = 0
  private timer: number = -1

  load(input: TabInput): void {
    this.fromPage = input.fromPage ?? input.launchedFromPageActivity ?? false
    this.tabs = (input.tabs ?? mainShell.tabs).slice().reverse()
    this.commit()
  }

  private commit(): void {
    mainShell.tabs = this.tabs.slice().reverse()
    mainShell.saveTabs()
  }

  savedTitles(): ArticleInput[] {
    return this.tabs.filter((tab: ArticleInput) => !!this.label(tab)).reverse()
  }

  label(tab: ArticleInput): string {
    return tab.displayText || tab.title || tab.pageTitle || ''
  }

  select(tab: ArticleInput): void {
    this.tabs = [tab, ...this.tabs.filter((item: ArticleInput) => item !== tab)]
    this.changed = true
    this.commit()
  }

  newTab(): ArticleInput {
    const input: ArticleInput = { action: 'newTab', title: 'Main Page' }
    return input
  }

  close(tab?: ArticleInput): void {
    const index = tab ? this.tabs.indexOf(tab) : 0
    if (index < 0 || !this.tabs.length) return
    this.dismiss()
    this.position = index
    this.removed = this.tabs.splice(index, tab ? 1 : this.tabs.length)
    this.changed = true
    this.commit()
    this.closedTitle = tab ? this.label(tab) : ''
    if (tab && !this.closedTitle) return
    this.undoVisible = true
    this.timer = setTimeout(() => this.dismiss(), 5000)
  }

  undo(): void {
    this.tabs.splice(this.position, 0, ...this.removed)
    this.commit()
    this.dismiss()
  }

  dismiss(): void {
    clearTimeout(this.timer)
    this.removed = []
    this.undoVisible = false
  }
}

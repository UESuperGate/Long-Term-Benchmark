import { TalkTemplateRecord, TalkTemplatesArgs } from '../model/TalkTemplatesPage/TalkTemplateRecord'
import { TalkLocalStore } from '../model/TalkLocalStore'

@ObservedV2
export class TalkTemplatesPageViewModel {
  @Trace pageTitle: string = ''
  @Trace namespace: string = ''
  @Trace templateManagement: boolean = false
  @Trace fromRevisionId: number = -1
  @Trace toRevisionId: number = -1
  @Trace tab: number = 0
  @Trace loading: boolean = true
  @Trace error: string = ''
  @Trace editing: boolean = false
  @Trace selectedIds: number[] = []
  @Trace userTemplates: TalkTemplateRecord[] = []
  @Trace examples: TalkTemplateRecord[] = []
  @Trace recentlyDeleted: TalkTemplateRecord[] = []
  private localStore?: TalkLocalStore
  private writeQueue: Promise<void> = Promise.resolve()

  setStore(store: TalkLocalStore): void { this.localStore = store }

  configure(args: TalkTemplatesArgs): void {
    this.pageTitle = args.pageTitle || args.title || ''
    this.namespace = args.namespace || 'Talk'
    this.templateManagement = args.templateManagement === true || args.savedMessages === true
    this.fromRevisionId = args.fromRevisionId ?? -1
    this.toRevisionId = args.toRevisionId ?? -1
    this.examples = []
    for (let index = 0; index < 11; index++) {
      this.examples.push({ id: -(index + 1), type: 0, order: index + 1,
        title: '', subject: '', message: '', exampleIndex: index })
    }
    this.loadTemplates()
  }

  async loadTemplates(): Promise<void> {
    this.loading = true
    this.error = ''
    try {
      if (!this.localStore) throw new Error('Local store is unavailable')
      await this.writeQueue
      this.userTemplates = await this.localStore.templates()
    } catch (error) { this.error = (error as Error).message }
    finally { this.loading = false }
  }

  visibleItems(): TalkTemplateRecord[] { return this.tab === 0 ? this.userTemplates : this.examples }
  selectTab(index: number): void { this.tab = index; this.endEditing() }
  beginEditing(): void {
    if (this.tab !== 0 || this.userTemplates.length === 0) return
    this.editing = true
    this.selectedIds = []
  }
  endEditing(): void { this.editing = false; this.selectedIds = [] }
  toggleSelected(item: TalkTemplateRecord): void {
    this.selectedIds = this.selectedIds.includes(item.id) ?
      this.selectedIds.filter((id: number) => id !== item.id) : [...this.selectedIds, item.id]
  }
  selectAll(): void { this.selectedIds = this.userTemplates.map((item: TalkTemplateRecord) => item.id) }
  unselectAll(): void { this.selectedIds = [] }

  async deleteSelected(): Promise<number> {
    const count = this.selectedIds.length
    this.recentlyDeleted = this.userTemplates.filter((item: TalkTemplateRecord) => this.selectedIds.includes(item.id))
    this.userTemplates = this.userTemplates.filter((item: TalkTemplateRecord) => !this.selectedIds.includes(item.id))
    this.renumber()
    this.endEditing()
    await this.persist()
    return count
  }

  async undoDeletion(): Promise<void> {
    this.userTemplates = [...this.userTemplates, ...this.recentlyDeleted]
      .sort((left: TalkTemplateRecord, right: TalkTemplateRecord) => left.order - right.order)
    this.recentlyDeleted = []
    this.renumber()
    await this.persist()
  }

  async saveFromReply(subject: string, message: string, selected?: TalkTemplateRecord): Promise<void> {
    if (!this.localStore) throw new Error('Local store is unavailable')
    await this.localStore.saveTemplate(subject, message, selected && selected.exampleIndex < 0 ? selected.id : 0)
    await this.loadTemplates()
    this.selectTab(0)
  }

  async moveItem(from: number, to: number): Promise<void> {
    if (!this.editing || from < 0 || to < 0 || from >= this.userTemplates.length || to >= this.userTemplates.length) return
    const reordered = [...this.userTemplates]
    const moved = reordered.splice(from, 1)[0]
    reordered.splice(to, 0, moved)
    this.userTemplates = reordered
    this.renumber()
    await this.persist()
  }

  private renumber(): void {
    this.userTemplates = this.userTemplates.map((item: TalkTemplateRecord, index: number): TalkTemplateRecord =>
      ({ id: item.id, type: item.type, order: index + 1, title: item.title,
        subject: item.subject, message: item.message, exampleIndex: item.exampleIndex }))
  }

  private async persist(): Promise<void> {
    if (!this.localStore) throw new Error('Local store is unavailable')
    const store = this.localStore
    const rows = [...this.userTemplates]
    this.writeQueue = this.writeQueue.then(() => store.replaceTemplates(rows))
    await this.writeQueue
  }
}

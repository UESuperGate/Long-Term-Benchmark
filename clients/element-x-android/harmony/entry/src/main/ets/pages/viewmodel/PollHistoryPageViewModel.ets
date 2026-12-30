import { PollHistoryAnswer, PollHistoryItem, PollHistoryPageParams } from '../model/PollHistoryPage/PollHistoryItem'

export interface PollHistoryResult {
  ongoing: PollHistoryItem[]
  past: PollHistoryItem[]
  hasMoreToLoad: boolean
}

export interface PollHistoryService {
  load(roomId: string): Promise<PollHistoryResult>
  loadMore(roomId: string): Promise<PollHistoryResult>
  respond(roomId: string, eventId: string, answerIds: string[]): Promise<void>
  endPoll(roomId: string, eventId: string): Promise<void>
}

@ObservedV2
export class PollHistoryPageViewModel {
  @Trace activeFilter: string = 'ongoing'
  @Trace ongoing: PollHistoryItem[] = []
  @Trace past: PollHistoryItem[] = []
  @Trace hasMoreToLoad: boolean = false
  @Trace isLoading: boolean = false
  @Trace confirmingEventId: string = ''
  @Trace error: boolean = false
  private roomId: string = ''
  private service?: PollHistoryService

  setService(service: PollHistoryService): void {
    this.service = service
    if (this.roomId) this.refresh()
  }

  load(params?: PollHistoryPageParams): void {
    this.roomId = params?.roomId ?? ''
    this.ongoing = params?.ongoing ?? []
    this.past = params?.past ?? []
    this.hasMoreToLoad = params?.hasMoreToLoad ?? false
    this.isLoading = params?.isLoading ?? false
    if (this.service && this.roomId) this.refresh()
    else if (!params?.ongoing && !params?.past) this.error = true
  }
  private apply(result: PollHistoryResult): void {
    this.ongoing = result.ongoing
    this.past = result.past
    this.hasMoreToLoad = result.hasMoreToLoad
  }
  async refresh(): Promise<void> {
    if (!this.service || !this.roomId) return
    this.isLoading = true
    try {
      this.apply(await this.service.load(this.roomId))
      this.error = false
      if (!this.ongoing.length && !this.past.length && this.hasMoreToLoad) await this.loadMore()
    } catch (_) { this.error = true }
    finally { this.isLoading = false }
  }
  items(): PollHistoryItem[] { return this.activeFilter === 'ongoing' ? this.ongoing : this.past }
  selectFilter(filter: string): void { this.activeFilter = filter }
  async selectAnswer(item: PollHistoryItem, answerId: string): Promise<void> {
    if (item.isEnded) return
    const selected = item.answers.filter((answer: PollHistoryAnswer) => answer.isSelected).map((answer: PollHistoryAnswer) => answer.id)
    const next = item.isMultipleSelection ?
      (selected.includes(answerId) ? selected.filter((id: string) => id !== answerId) : [...selected, answerId]) : [answerId]
    if (next.length > item.maxSelections) return
    const service = this.service
    if (!service || !this.roomId) { this.error = true; return }
    try { await service.respond(this.roomId, item.eventId, next) }
    catch (error) { this.error = true; console.error('Poll response failed: ' + String(error)); return }
    const updated: PollHistoryItem = {
      eventId: item.eventId, formattedDate: item.formattedDate, question: item.question,
      answers: item.answers.map((answer: PollHistoryAnswer): PollHistoryAnswer => ({
        id: answer.id, text: answer.text, votesCount: answer.votesCount,
        isSelected: next.includes(answer.id), isEnabled: answer.isEnabled
      })),
      isEnded: item.isEnded, isMine: item.isMine, isEditable: item.isEditable,
      isMultipleSelection: item.isMultipleSelection, maxSelections: item.maxSelections,
      isDisclosed: item.isDisclosed
    }
    if (this.activeFilter === 'ongoing') this.ongoing = this.ongoing.map((entry: PollHistoryItem) => entry.eventId === item.eventId ? updated : entry)
    else this.past = this.past.map((entry: PollHistoryItem) => entry.eventId === item.eventId ? updated : entry)
  }
  requestEnd(eventId: string): void { this.confirmingEventId = eventId }
  cancelEnd(): void { this.confirmingEventId = '' }
  async confirmEnd(): Promise<void> {
    const eventId = this.confirmingEventId
    const service = this.service
    if (!eventId || !service || !this.roomId) { this.error = true; return }
    try { await service.endPoll(this.roomId, eventId) }
    catch (error) { this.error = true; console.error('End poll failed: ' + String(error)); return }
    this.confirmingEventId = ''
    const item = this.ongoing.find((entry: PollHistoryItem) => entry.eventId === eventId)
    if (item) {
      this.ongoing = this.ongoing.filter((entry: PollHistoryItem) => entry.eventId !== eventId)
      this.past = [...this.past, {
        eventId: item.eventId, formattedDate: item.formattedDate, question: item.question,
        answers: item.answers, isEnded: true, isMine: item.isMine, isEditable: false,
        isMultipleSelection: item.isMultipleSelection, maxSelections: item.maxSelections,
        isDisclosed: item.isDisclosed
      } as PollHistoryItem]
    }
  }
  async loadMore(): Promise<void> {
    if (!this.service || !this.roomId || !this.hasMoreToLoad) return
    const service = this.service
    const roomId = this.roomId
    this.isLoading = true
    try { this.apply(await service.loadMore(roomId)); this.error = false }
    catch (_) { this.error = true }
    finally { this.isLoading = false }
  }
}

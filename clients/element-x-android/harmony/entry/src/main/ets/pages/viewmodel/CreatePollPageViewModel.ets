import { CreatePollPageParams } from '../model/CreatePollPage/CreatePollForm'

export interface PollRepository {
  getPoll(eventId: string): Promise<CreatePollPageParams>
  savePoll(roomId: string, eventId: string | undefined, question: string, answers: string[],
    isDisclosed: boolean, maxSelections: number): Promise<void>
  deletePoll(eventId: string): Promise<void>
}

@ObservedV2
export class CreatePollPageViewModel {
  @Trace pollEventId: string = ''
  @Trace question: string = ''
  @Trace answers: string[] = ['', '']
  @Trace isDisclosed: boolean = true
  @Trace maxSelections: number = 1
  @Trace showBackConfirmation: boolean = false
  @Trace showDeleteConfirmation: boolean = false
  @Trace loading: boolean = false
  @Trace saveError: boolean = false
  private roomId: string = ''
  private repository?: PollRepository
  private initialForm: string = ''

  setRepository(repository: PollRepository): void {
    this.repository = repository
    if (this.pollEventId) this.loadExisting()
  }

  load(params?: CreatePollPageParams): void {
    this.pollEventId = params?.pollEventId ?? ''
    this.roomId = params?.roomId ?? ''
    this.question = params?.question ?? ''
    this.answers = params?.answers ?? ['', '']
    this.isDisclosed = params?.isDisclosed ?? true
    this.maxSelections = params?.maxSelections ?? 1
    this.initialForm = this.formSignature()
    if (this.pollEventId && this.repository) this.loadExisting()
  }
  private async loadExisting(): Promise<void> {
    const repository = this.repository
    if (!repository || !this.pollEventId) return
    this.loading = true
    try {
      const poll = await repository.getPoll(this.pollEventId)
      this.question = poll.question ?? ''
      this.answers = poll.answers ?? ['', '']
      this.isDisclosed = poll.isDisclosed ?? true
      this.maxSelections = poll.maxSelections ?? 1
      this.initialForm = this.formSignature()
    } catch (error) {
      this.saveError = true
      console.error('Poll load failed: ' + String(error))
    } finally {
      this.loading = false
    }
  }
  private formSignature(): string {
    return JSON.stringify([this.question, this.answers, this.isDisclosed, this.maxSelections])
  }
  isDirty(): boolean { return this.formSignature() !== this.initialForm }
  isEdit(): boolean { return this.pollEventId.length > 0 }
  canSave(): boolean {
    return this.question.trim().length > 0 && this.answers.length >= 2 &&
      this.answers.every((answer: string) => answer.trim().length > 0)
  }
  canAddAnswer(): boolean { return this.answers.length < 20 }
  canDeleteAnswer(): boolean { return this.answers.length > 2 }
  setQuestion(value: string): void { this.question = value }
  setAnswer(index: number, value: string): void {
    this.answers = this.answers.map((answer: string, i: number) => i === index ? value.substring(0, 240) : answer)
  }
  addAnswer(): void { if (this.canAddAnswer()) this.answers = [...this.answers, ''] }
  removeAnswer(index: number): void {
    if (!this.canDeleteAnswer()) return
    this.answers = this.answers.filter((_answer: string, i: number) => i !== index)
    this.maxSelections = Math.min(this.maxSelections, this.answers.length)
  }
  changeMaxSelections(delta: number): void {
    this.maxSelections = Math.max(1, Math.min(this.answers.length, this.maxSelections + delta))
  }
  toggleAnonymous(): void { this.isDisclosed = !this.isDisclosed }
  confirmBack(): boolean {
    this.showBackConfirmation = this.isDirty()
    return !this.showBackConfirmation
  }
  dismissDialogs(): void {
    this.showBackConfirmation = false
    this.showDeleteConfirmation = false
  }
  requestDelete(): void { if (this.isEdit()) this.showDeleteConfirmation = true }
  async save(): Promise<void> {
    if (!this.canSave() || this.loading) return
    this.loading = true
    this.saveError = false
    try {
      if (!this.repository || !this.roomId) throw new Error('Poll repository unavailable')
      await this.repository.savePoll(this.roomId, this.pollEventId || undefined, this.question.trim(),
        this.answers.map((answer: string) => answer.trim()), this.isDisclosed, this.maxSelections)
    } catch (error) {
      this.saveError = true
      console.error('Poll save failed: ' + String(error))
    } finally {
      this.loading = false
    }
  }
  async deletePoll(): Promise<void> {
    if (!this.pollEventId || !this.repository) { this.saveError = true; return }
    this.loading = true
    try { await this.repository.deletePoll(this.pollEventId) }
    catch (error) { this.saveError = true; console.error('Poll delete failed: ' + String(error)) }
    finally { this.loading = false; this.showDeleteConfirmation = false }
  }
}

import { RoomDirectoryRoom } from '../model/RoomDirectoryPage/RoomDirectoryRoom'

export interface RoomDirectoryBatch {
  rooms: RoomDirectoryRoom[]
  hasMoreToLoad: boolean
}

export interface RoomDirectoryService {
  filter(query: string, batchSize: number, viaServerName?: string): Promise<RoomDirectoryBatch>
  loadMore(): Promise<RoomDirectoryBatch>
}

@ObservedV2
export class RoomDirectoryPageViewModel {
  @Trace query: string = ''
  @Trace rooms: RoomDirectoryRoom[] = []
  @Trace hasMoreToLoad: boolean = false
  @Trace loading: boolean = false
  @Trace error: boolean = false
  private searchTimer: number = 0
  private generation: number = 0
  private service?: RoomDirectoryService

  setService(service: RoomDirectoryService): void {
    this.service = service
    this.search(this.query)
  }

  search(query: string): void {
    this.query = query
    this.generation++
    const generation = this.generation
    if (this.searchTimer) { clearTimeout(this.searchTimer) }
    this.loading = false
    this.searchTimer = setTimeout(() => { this.filter(query, generation) }, 300)
  }

  private async filter(query: string, generation: number): Promise<void> {
    if (!this.service) {
      this.error = true
      return
    }
    this.loading = true
    this.error = false
    try {
      const batch = await this.service.filter(query, 20)
      if (generation !== this.generation) return
      this.rooms = batch.rooms
      this.hasMoreToLoad = batch.hasMoreToLoad
    } catch (_) {
      if (generation === this.generation) this.error = true
    } finally {
      if (generation === this.generation) this.loading = false
    }
  }

  async loadMore(): Promise<void> {
    if (!this.service || !this.hasMoreToLoad || this.loading) return
    const generation = this.generation
    this.loading = true
    try {
      const batch = await this.service.loadMore()
      if (generation !== this.generation) return
      this.rooms = this.rooms.concat(batch.rooms)
      this.hasMoreToLoad = batch.hasMoreToLoad
      this.error = false
    } catch (_) {
      if (generation === this.generation) this.error = true
    } finally {
      if (generation === this.generation) this.loading = false
    }
  }

  dispose(): void {
    if (this.searchTimer) { clearTimeout(this.searchTimer) }
    this.generation++
  }
}

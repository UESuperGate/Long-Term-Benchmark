import { HomeRoom } from '../model/HomePage/HomeRoom'
import { SpaceRoom } from '../../components/SpaceRoomItemView/SpaceRoomItemViewModels'

@ObservedV2
export class HomePageViewModel {
  @Trace loading: boolean = true
  @Trace account: string = ''
  @Trace rooms: HomeRoom[] = []
  @Trace spaces: SpaceRoom[] = []
  @Trace selectedSpace: string = ''
  @Trace selected: number[] = []
  @Trace search: boolean = false
  @Trace globalSearch: boolean = false
  @Trace messages: boolean = false
  @Trace query: string = ''
  @Trace dialog: string = ''
  @Trace banner: number = -1
  @Trace showIndicator: boolean = false
  @Trace canExplore: boolean = false
  @Trace canReport: boolean = true
  @Trace incomingVerification: boolean = false
  @Trace localNetwork: boolean = false
  @Trace ignoredPusher: boolean = false
  @Trace history: HomeRoom[] = []
  @Trace current?: HomeRoom
  readonly labels: Resource[] = [$r('app.string.screen_roomlist_filter_unreads'), $r('app.string.screen_roomlist_filter_people'),
    $r('app.string.screen_roomlist_filter_rooms'), $r('app.string.screen_roomlist_filter_favourites'), $r('app.string.screen_roomlist_filter_invites')]
  readonly empty: Resource[] = [$r('app.string.screen_roomlist_filter_unreads_empty_state_title'), $r('app.string.screen_roomlist_filter_people_empty_state_title'),
    $r('app.string.screen_roomlist_filter_rooms_empty_state_title'), $r('app.string.screen_roomlist_filter_favourites_empty_state_title'),
    $r('app.string.screen_roomlist_filter_invites_empty_state_title')]
  readonly titles: Resource[] = [$r('app.string.banner_set_up_recovery_title'), $r('app.string.confirm_recovery_key_banner_title'), $r('app.string.full_screen_intent_banner_title'),
    $r('app.string.banner_battery_optimization_title_android'), $r('app.string.banner_new_sound_title')]
  readonly descriptions: Resource[] = [$r('app.string.banner_set_up_recovery_content'), $r('app.string.confirm_recovery_key_banner_message'), $r('app.string.full_screen_intent_banner_message'),
    $r('app.string.banner_battery_optimization_content_android'), $r('app.string.banner_new_sound_message')]
  applyRooms(rooms: HomeRoom[]): void {
    const seen: Set<string> = new Set<string>()
    const next: HomeRoom[] = []
    rooms.forEach((room: HomeRoom) => {
      if (!room.id || seen.has(room.id)) return
      seen.add(room.id)
      next.push(room)
    })
    this.rooms = next
    this.loading = false
  }
  applySpaces(spaces: SpaceRoom[]): void {
    const seen: Set<string> = new Set<string>()
    this.spaces = spaces.filter((space: SpaceRoom) => {
      const id = String(space.roomId)
      if (!id || seen.has(id)) return false
      seen.add(id)
      return true
    })
    if (this.selectedSpace && !this.spaces.some((space: SpaceRoom) => String(space.roomId) === this.selectedSpace)) {
      this.selectedSpace = ''
    }
  }
  selectSpace(space: SpaceRoom): void {
    this.selectedSpace = String(space.roomId)
  }
  selectedSpaceName(): string {
    return this.spaces.find((space: SpaceRoom) => String(space.roomId) === this.selectedSpace)?.displayName ?? ''
  }
  filters(): number[] {
    return this.selected.concat([0, 1, 2, 3, 4].filter((n: number) => !this.selected.includes(n) &&
      (!this.selected.includes(4) || n === 4) && !(n === 4 && this.selected.length > 0) &&
      !(n === 1 && this.selected.includes(2)) && !(n === 2 && this.selected.includes(1))))
  }
  toggle(n: number): void {
    if (this.selected.includes(n)) {
      this.selected = this.selected.filter((x: number) => x !== n)
      return
    }
    if (n === 4) {
      this.selected = [4]
      return
    }
    this.selected = [n].concat(this.selected.filter((x: number) => x !== 4 &&
      !((n === 1 && x === 2) || (n === 2 && x === 1))))
  }
  visible(): HomeRoom[] {
    if (this.search && !this.query.trim() && this.globalSearch) return this.history
    return this.rooms.filter((room: HomeRoom) => {
      if (this.search) {
        const term = this.query.trim().toLowerCase()
        if (!term) return false
        if (this.globalSearch && room.type === 'Invite') return false
        return (this.messages ? room.message : room.name).toLowerCase().includes(term)
      }
      if (this.selectedSpace && this.selectedSpace !== room.space) return false
      return this.selected.every((n: number) => [!!room.unread, !!room.direct, !room.direct, !!room.favorite, room.type === 'Invite'][n])
    })
  }
  update(action: string): void {
    const room = this.current
    if (!room) return
    if (action === 'remove') {
      this.rooms = this.rooms.filter((item: HomeRoom) => item.id !== room.id)
      return
    }
    if (action === 'favorite') room.favorite = !room.favorite
    if (action === 'mark') room.unread = room.unread ? 0 : 1
    if (action === 'accept') room.type = 'Room'
    this.rooms = this.rooms.slice()
  }
  closeSearch(): void {
    this.query = ''
    this.messages = false
    this.search = false
  }
}

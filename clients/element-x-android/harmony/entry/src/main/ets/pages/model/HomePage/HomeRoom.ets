export interface HomeRoom {
  id: string
  name: string
  message: string
  time?: string
  url?: string
  space?: string
  type?: string
  unread?: number
  direct?: boolean
  favorite?: boolean
  eventId?: string
  muted?: boolean
  mentioned?: boolean
  ongoing?: boolean
  tombstoned?: boolean
  sender?: string
}

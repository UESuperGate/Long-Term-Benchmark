export interface CreatePollPageParams {
  roomId?: string
  pollEventId?: string
  question?: string
  answers?: string[]
  isDisclosed?: boolean
  maxSelections?: number
}

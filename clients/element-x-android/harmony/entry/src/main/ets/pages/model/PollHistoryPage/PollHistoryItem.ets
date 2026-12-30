export interface PollHistoryAnswer {
  id: string
  text: string
  votesCount: number
  isSelected: boolean
  isEnabled: boolean
}

export interface PollHistoryItem {
  eventId: string
  formattedDate: string
  question: string
  answers: PollHistoryAnswer[]
  isEnded: boolean
  isMine: boolean
  isEditable: boolean
  isMultipleSelection: boolean
  maxSelections: number
  isDisclosed: boolean
}

export interface PollHistoryPageParams {
  roomId?: string
  ongoing?: PollHistoryItem[]
  past?: PollHistoryItem[]
  hasMoreToLoad?: boolean
  isLoading?: boolean
}

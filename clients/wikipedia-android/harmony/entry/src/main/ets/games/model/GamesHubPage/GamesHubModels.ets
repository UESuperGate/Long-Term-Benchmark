export type GamesHubLoadState = 'loading' | 'success' | 'error'
export type GamesHubCardState = 'preview' | 'progress' | 'completed'

export class GamesHubCard {
  date: Date
  state: GamesHubCardState
  eventOne: string
  eventTwo: string
  imageOne: string
  imageTwo: string
  question: number
  score: number
  total: number

  constructor(date: Date, state: GamesHubCardState = 'preview', eventOne: string = '', eventTwo: string = '',
    imageOne: string = '', imageTwo: string = '', question: number = 0, score: number = 0, total: number = 5) {
    this.date = date
    this.state = state
    this.eventOne = eventOne
    this.eventTwo = eventTwo
    this.imageOne = imageOne
    this.imageTwo = imageTwo
    this.question = question
    this.score = score
    this.total = total
  }
}

export class GamesHubLanguage {
  code: string
  name: string
  supported: boolean

  constructor(code: string, name: string, supported: boolean) {
    this.code = code
    this.name = name
    this.supported = supported
  }
}

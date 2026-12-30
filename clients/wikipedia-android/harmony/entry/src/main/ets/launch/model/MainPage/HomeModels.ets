export interface HomeParams {
  title?: string
  wikiSite?: string
  did_you_know_items?: string[]
  item?: Object
  login_request_source?: string
  newTab?: boolean
  invokeSource?: string
  create_account_first?: boolean
  source?: string
  preview?: boolean
  exportList?: boolean
  share?: boolean
  discover?: boolean
  readingListMode?: string
  readingListTitle?: string
  voiceSearch?: boolean
}

export class FeedStory {
  title: string
  description: string
  extract: string
  image: string

  constructor(title: string, description: string, extract: string, image: string) {
    this.title = title
    this.description = description
    this.extract = extract
    this.image = image
  }
}

export class HomeDialog {
  title: ResourceStr
  message: ResourceStr
  confirm: ResourceStr
  cancel?: ResourceStr
  action?: () => void
  negative?: () => void

  constructor(title: ResourceStr, message: ResourceStr, confirm: ResourceStr, cancel?: ResourceStr,
    action?: () => void, negative?: () => void) {
    this.title = title
    this.message = message
    this.confirm = confirm
    this.cancel = cancel
    this.action = action
    this.negative = negative
  }
}

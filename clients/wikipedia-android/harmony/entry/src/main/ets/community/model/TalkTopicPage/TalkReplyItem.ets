export class TalkReplyItem {
  id: string = ''
  name: string = ''
  html: string = ''
  author: string = ''
  timestamp: string = ''
  level: number = 1
  isExpanded: boolean = true
  isFirstTopLevel: boolean = false
  isLastSibling: boolean = false
  replies: TalkReplyItem[] = []
}

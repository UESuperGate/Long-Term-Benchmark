@ObservedV2
export class ArchivedTalkPageRow {
  @Trace prefixedText: string = ''
  @Trace displayText: string = ''
  @Trace description: string = ''
  @Trace thumbUrl: string = ''

  constructor(prefixedText: string, displayText: string, description: string = '', thumbUrl: string = '') {
    this.prefixedText = prefixedText
    this.displayText = displayText
    this.description = description
    this.thumbUrl = thumbUrl
  }
}

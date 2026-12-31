export interface ConversationTestItem {
  id: number
  text: string
  incoming: boolean
}

@ObservedV2
export class InternalConversationTestPageViewModel {
  // TODO(data-layer): replace with the paged, cached Android test data source.
  @Trace items: ConversationTestItem[] = []

  constructor() {
    const words: string[] = ['A', 'Test', 'Message', 'To', 'Display', 'Content', 'In', 'Bubbles', 'User', 'Signal', 'The']
    for (let i = 0; i < 500; i++) {
      const length = 1 + Math.floor(Math.random() * 3)
      let body = ''
      for (let j = 0; j < length; j++) {
        const word = words[Math.floor(Math.random() * words.length)]
        body += (j === 0 ? '' : ' ') + word
      }
      this.items.push({ id: i, text: body, incoming: Math.random() < 0.5 })
    }
  }
}

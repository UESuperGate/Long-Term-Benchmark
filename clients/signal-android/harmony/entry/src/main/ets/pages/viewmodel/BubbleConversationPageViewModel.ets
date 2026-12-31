export interface BubbleMessageMock {
  id: string
  incoming: boolean
  body: Resource
}

@ObservedV2
export class BubbleConversationPageViewModel {
  // TODO(data-layer): Hydrate from bubble URI / conversation arguments.
  @Trace title: string = 'Alice'
  @Trace messages: BubbleMessageMock[] = [
    { id: '1', incoming: true, body: $r('app.string.ConversationSettingsFragment__message') },
    { id: '2', incoming: false, body: $r('app.string.DateUtils_just_now') }
  ]
}
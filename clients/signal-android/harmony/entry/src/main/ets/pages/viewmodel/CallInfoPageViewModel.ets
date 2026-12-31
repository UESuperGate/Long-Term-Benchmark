@ObservedV2
export class CallInfoPageViewModel {
  // TODO(data-layer): Bind call peer and call_message_ids from navigation args.
  @Trace displayName: string = 'Alice'
  @Trace callRows: string[] = ['Incoming voice call', 'Outgoing video call']
}
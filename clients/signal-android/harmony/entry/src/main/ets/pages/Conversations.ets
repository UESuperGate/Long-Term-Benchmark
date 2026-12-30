import { MediaPanel } from '../components/MediaPanel';
import { common } from '@kit.AbilityKit';
import picker from '@ohos.file.picker';
import fileUri from '@ohos.file.fileuri';
import uniformTypeDescriptor from '@ohos.data.uniformTypeDescriptor';
import { CONTROLLED_REGISTRATION_ORIGIN } from '../platform/RegistrationProfile';
import { RegistrationState, RegistrationStateStore } from '../platform/RegistrationState';
import { RegistrationTransport } from '../platform/RegistrationTransport';
import { IncomingMessages } from '../platform/IncomingMessages';
import { OutgoingSessions, sessionDestination } from '../platform/OutgoingSessions';
import { ConversationHistoryRepository, ConversationHistorySnapshot } from '../platform/ConversationHistoryRepository';
import { HistoryMessage, HistoryThread, historyThreads } from '../core/ConversationHistory';
import { PORTABLE_WAVEFORMS_ENABLED } from '../platform/WaveformProfile';
import { SignalAttachmentPointer } from '../platform/SignalAttachment';
import { MessageAttachment } from './MessageAttachment';
import { prepareAndUploadAttachment } from '../platform/OutgoingAttachments';
import { signalVoiceRecorder } from '../platform/SignalVoiceRecorder';

@Component
export struct Conversations {
  @Prop initialDestination: string = '';
  @Prop expectedAccount: string = '';
  onBack: () => void = () => {};
  @State private rows: HistoryThread[] = [];
  @State private messages: HistoryMessage[] = [];
  @State private selected: string = '';
  @State private recipient: string = '';
  @State private pendingFile: string = '';
  @State private query: string = '';
  @State private keyboard: boolean = false;
  @State private draft: string = '';
  @State private archived: boolean = false;
  @State private busy: boolean = false;
  @State private error: string = '';
  @State private recording: boolean = false;
  @State private paused: boolean = false;
  @State private peaks: number[] = [];
  @State private elapsed: number = 0;
  private saved: RegistrationState | null = null;
  private repository: ConversationHistoryRepository | null = null;
  private snapshot: ConversationHistorySnapshot = { messages: [], preferences: [], attachments: {} };

  aboutToAppear(): void {
    signalVoiceRecorder.meter = (peaks: number[], elapsed: number, paused: boolean) => {
      this.peaks = peaks; this.elapsed = elapsed; this.paused = paused;
    };
    signalVoiceRecorder.changed = (recording: boolean) => { this.recording = recording; };
    signalVoiceRecorder.failed = (message: string) => { this.error = message; };
    this.run(async () => {
      await this.reload();
      if (this.initialDestination) await this.open(this.initialDestination);
    });
  }

  aboutToDisappear(): void {
    signalVoiceRecorder.cancel().catch(() => {});
    signalVoiceRecorder.meter = () => {};
    signalVoiceRecorder.changed = () => {};
    signalVoiceRecorder.failed = () => {};
  }

  private directory(): string { return (this.getUIContext().getHostContext() as common.UIAbilityContext).filesDir; }

  private async run(operation: () => Promise<void>): Promise<void> {
    if (this.busy) return;
    this.busy = true; this.error = '';
    try { await operation(); }
    catch (error) { this.error = (error as Error).message || 'Could not update chats'; }
    finally { this.busy = false; }
  }

  private async reload(): Promise<void> {
    const state = await new RegistrationStateStore(CONTROLLED_REGISTRATION_ORIGIN).read();
    if (!state?.account) throw new Error('Finish registration to open your chats');
    if (this.expectedAccount && this.expectedAccount !== state.account.uuid) throw new Error('Registered account changed');
    this.saved = state;
    this.repository = new ConversationHistoryRepository(this.directory(), state.account.uuid);
    this.snapshot = await this.repository.read();
    this.pendingFile = this.selected ? (await new OutgoingSessions(this.directory(), state.account.uuid, this.selected)
      .pendingAttachment())?.name ?? '' : '';
    this.updateRows();
  }

  private updateRows(): void {
    this.rows = historyThreads(this.snapshot.messages, this.snapshot.preferences, this.query, this.archived);
    this.messages = this.snapshot.messages.filter(message => message.destination === this.selected);
  }

  private async open(destination: string): Promise<void> {
    const nextDestination = sessionDestination(destination);
    if (this.selected !== nextDestination) this.draft = '';
    this.selected = nextDestination;
    this.pendingFile = '';
    this.updateRows();
    const row = historyThreads(this.snapshot.messages, this.snapshot.preferences, '', this.archived)
      .find(value => value.destination === this.selected);
    if (row && this.repository) {
      await this.repository.preference(row.destination, row.title, row.pinned, row.archived, row.timestamp);
      await this.reload();
    }
    if (this.saved?.account) {
      this.pendingFile = (await new OutgoingSessions(this.directory(), this.saved.account.uuid, this.selected)
        .pendingAttachment())?.name ?? '';
    }
  }

  private async chooseAttachment(localUri: string = ''): Promise<void> {
    const state = this.saved;
    const destination = this.selected;
    if (!state?.account || !destination) return;
    const sessions = new OutgoingSessions(this.directory(), state.account.uuid, destination);
    if (await sessions.pendingMessage() || await sessions.pendingAttachment()) throw new Error('Send or discard the pending item first');
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    const documents = localUri ? [localUri] : await new picker.DocumentViewPicker(context).select(options);
    if (!documents.length) return;
    if (destination !== this.selected || this.saved?.account?.uuid !== state.account.uuid) throw new Error('The selected chat changed');
    const name = new fileUri.FileUri(documents[0]).name;
    const extension = name.lastIndexOf('.');
    let mime = 'application/octet-stream';
    if (extension >= 0) {
      const type = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(name.substring(extension));
      if (type) mime = uniformTypeDescriptor.getTypeDescriptor(type).mimeTypes[0] ?? mime;
    }
    const transport = new RegistrationTransport(CONTROLLED_REGISTRATION_ORIGIN);
    if (!(await sessions.restore())) {
      await sessions.establish(state.credentials.registrationId,
        await transport.claimRemotePreKeys(state.account, state.credentials.password, destination));
    }
    await sessions.stageAttachment(documents[0], name, mime);
    await this.reload();
  }

  private async discardAttachment(): Promise<void> {
    if (!this.saved?.account || !this.selected) return;
    await new OutgoingSessions(this.directory(), this.saved.account.uuid, this.selected).discardPendingAttachment();
    await this.reload();
  }

  private async startRecording(): Promise<void> {
    const state = this.saved;
    const destination = this.selected;
    if (!state?.account || !destination) throw new Error('Open a chat first');
    const sessions = new OutgoingSessions(this.directory(), state.account.uuid, destination);
    if (await sessions.pendingMessage() || await sessions.pendingAttachment()) throw new Error('Send or discard the pending item first');
    if (!(await sessions.restore())) {
      const transport = new RegistrationTransport(CONTROLLED_REGISTRATION_ORIGIN);
      await sessions.establish(state.credentials.registrationId,
        await transport.claimRemotePreKeys(state.account, state.credentials.password, destination));
    }
    if (destination !== this.selected) throw new Error('The selected chat changed');
    await signalVoiceRecorder.start(this.getUIContext().getHostContext() as common.UIAbilityContext);
  }

  private async finishRecording(): Promise<void> {
    if (!this.saved?.account || !this.selected) throw new Error('Open a chat first');
    await signalVoiceRecorder.stopAndStage(new OutgoingSessions(this.directory(), this.saved.account.uuid, this.selected));
    await this.reload();
  }

  private async changePreference(pin: boolean): Promise<void> {
    const row = this.rows.find(value => value.destination === this.selected);
    if (!row || !this.repository) return;
    await this.repository.preference(row.destination, row.title, pin ? !row.pinned : row.pinned,
      pin ? row.archived : !row.archived, row.timestamp);
    if (!pin) this.selected = '';
    await this.reload();
  }

  private async sync(): Promise<void> {
    await this.reload();
    const state = this.saved;
    if (!state?.account) return;
    const transport = new RegistrationTransport(CONTROLLED_REGISTRATION_ORIGIN);
    const inbox = await transport.encryptedInbox(state.account, state.credentials.password);
    for (const envelope of inbox) {
      const pni = envelope.destinationUuid === 'PNI:' + state.account.pni;
      const receiver = new IncomingMessages(this.directory(), state.account.uuid, pni ? 'pni' : 'aci',
        PORTABLE_WAVEFORMS_ENABLED, pni ? 'PNI:' + state.account.pni : state.account.uuid);
      await receiver.accept(envelope, pni ? state.credentials.pniRegistrationId : state.credentials.registrationId);
      await transport.acknowledgeIncoming(state.account, state.credentials.password, envelope.id);
    }
    await this.reload();
    if (this.selected) await this.open(this.selected);
  }

  private async send(): Promise<void> {
    const state = this.saved;
    if (!state?.account || !this.selected) return;
    const transport = new RegistrationTransport(CONTROLLED_REGISTRATION_ORIGIN);
    const sessions = new OutgoingSessions(this.directory(), state.account.uuid, this.selected);
    if (!(await sessions.restore())) {
      const bundle = await transport.claimRemotePreKeys(state.account, state.credentials.password, this.selected);
      await sessions.establish(state.credentials.registrationId, bundle);
    }
    const pending = await sessions.pendingMessage();
    const attachment = await sessions.pendingAttachment();
    if (!pending && !attachment && !this.draft.trim()) throw new Error('Enter a message or choose a file');
    let envelope = pending;
    if (!envelope && attachment) {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      const prepared = await prepareAndUploadAttachment(context, state, sessions, transport);
      envelope = await sessions.queueAttachment(state.credentials.registrationId, prepared.id, this.draft);
    }
    if (!envelope) envelope = await sessions.queueText(state.credentials.registrationId, this.draft);
    if (!pending) this.draft = '';
    await this.reload();
    try {
      await transport.sendEncrypted(state.account, state.credentials.password, envelope);
      await sessions.acknowledge(envelope.timestamp);
    } finally { await this.reload(); }
  }

  build() {
    if (this.keyboard) {
      MediaPanel({
        onBack: () => { this.keyboard = false; },
        onPick: (emoji: string, uri: string) => {
          if (!this.keyboard || this.busy || !this.selected) return;
          this.keyboard = false;
          if (uri) this.run(async () => this.chooseAttachment(uri));
          this.draft += emoji;
        }
      })
    } else {
      Column({ space: 12 }) {
        Row({ space: 12 }) {
          Button('Back').id('signal-chats-back').enabled(!this.busy).onClick(() => {
            signalVoiceRecorder.cancel().catch(() => {});
            if (this.selected) { this.draft = ''; this.selected = ''; this.updateRows(); } else this.onBack();
          })
          Text(this.selected ? this.selected : 'Chats').fontSize(22).layoutWeight(1)
          Button('Refresh').id('signal-chats-refresh').enabled(!this.busy && !this.recording).onClick(() => this.run(async () => this.sync()))
        }.width('100%')
        if (this.error) { Text(this.error).id('signal-chats-error').fontColor('#A02020') }
        if (!this.selected) {
          TextInput({ placeholder: 'Search messages', text: this.query }).id('signal-chats-search')
            .onChange(value => { this.query = value; this.updateRows(); })
          Button(this.archived ? 'Show chats' : 'Archived chats').id('signal-chats-archived')
            .onClick(() => { this.archived = !this.archived; this.updateRows(); })
          Row({ space: 8 }) {
            TextInput({ placeholder: 'Recipient', text: this.recipient }).id('signal-chats-recipient').layoutWeight(1)
              .onChange(value => this.recipient = value)
            Button('New chat').id('signal-chats-new').enabled(!this.busy)
              .onClick(() => this.run(async () => this.open(this.recipient.trim())))
          }.width('100%')
          if (!this.rows.length && !this.busy) { Text('No conversations').id('signal-chats-empty') }
          List() {
            ForEach(this.rows, (row: HistoryThread) => {
              ListItem() {
                Column({ space: 4 }) {
                  Text((row.pinned ? 'Pinned · ' : '') + row.title).fontWeight(FontWeight.Medium)
                  Text(row.snippet).maxLines(2)
                  if (row.unread) { Text(String(row.unread) + ' unread') }
                }.alignItems(HorizontalAlign.Start).padding(12).width('100%')
                  .onClick(() => this.run(async () => this.open(row.destination)))
              }
            }, (row: HistoryThread) => row.destination)
          }.layoutWeight(1).width('100%').id('signal-chats-list')
        } else {
          Row({ space: 8 }) {
            Button('Pin / unpin').id('signal-chat-pin').enabled(!this.busy && !this.recording)
              .onClick(() => this.run(async () => this.changePreference(true)))
            Button('Archive / unarchive').id('signal-chat-archive').enabled(!this.busy && !this.recording)
              .onClick(() => this.run(async () => this.changePreference(false)))
          }
          List() {
            ForEach(this.messages, (message: HistoryMessage) => {
              ListItem() {
                Column({ space: 4 }) {
                  Text(message.text || message.attachmentNames.join(', ')).id('signal-chat-message-' + message.id)
                  ForEach(this.snapshot.attachments[message.id] ?? [], (pointer: SignalAttachmentPointer, index: number) => {
                    MessageAttachment({pointer, owner: this.saved?.account?.uuid ?? '',
                      controlId: 'signal-chat-attachment-' + message.id + '-' + String(index)})
                  }, (pointer: SignalAttachmentPointer, index: number) => pointer.remoteId + ':' + String(index))
                  Text(message.outgoing ? message.deliveryStatus ?? (message.pending ? 'Sending…' : 'Sent') : 'Received')
                    .fontSize(12).id('signal-chat-message-status-' + message.id)
                }.width('100%').padding(12).alignItems(message.outgoing ? HorizontalAlign.End : HorizontalAlign.Start)
              }
            }, (message: HistoryMessage) => message.id)
          }.layoutWeight(1).width('100%').id('signal-chat-messages')
          TextInput({ placeholder: 'Message', text: this.draft }).id('signal-chat-compose').enabled(!this.busy && !this.recording)
            .onChange(value => this.draft = value)
          if (this.pendingFile) {
            Text(this.pendingFile).id('signal-chat-pending-file')
            Button('Discard file').id('signal-chat-discard-file').enabled(!this.busy)
              .onClick(() => this.run(async () => this.discardAttachment()))
          }
          Button('Media keyboard').enabled(!this.busy && !this.pendingFile && !this.recording)
            .onClick(() => { this.keyboard = true; })
          Button('Attach file').id('signal-chat-attach').enabled(!this.busy && !this.pendingFile && !this.recording)
            .onClick(() => this.run(async () => this.chooseAttachment()))
          if (this.recording) {
            Row({ space: 6 }) {
              Text((this.elapsed / 1000).toFixed(1) + ' s').fontSize(13)
              Row({ space: 1 }) {
                ForEach(this.peaks, (value: number) => {
                  Row().width(2).height(2 + value * 0.26).backgroundColor('#2558C4')
                }, (value: number, index: number) => index + '-' + value)
              }.height(32)
              Button(this.paused ? 'Resume' : 'Pause').enabled(!this.busy).fontSize(13)
                .onClick(() => this.run(async () => signalVoiceRecorder.setPaused(!this.paused)))
            }
            Button('Finish recording').id('signal-chat-record-finish').enabled(!this.busy)
              .onClick(() => this.run(async () => this.finishRecording()))
            Button('Cancel recording').id('signal-chat-record-cancel').enabled(!this.busy)
              .onClick(() => this.run(async () => signalVoiceRecorder.cancel()))
          } else {
            Button('Record voice message').id('signal-chat-record').enabled(!this.busy && !this.pendingFile)
              .onClick(() => this.run(async () => this.startRecording()))
          }
          Button('Send / retry').id('signal-chat-send').enabled(!this.busy && !this.recording).onClick(() => this.run(async () => this.send()))
        }
      }.padding(16).width('100%').height('100%')
    }
  }
}

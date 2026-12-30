import picker from '@ohos.file.picker'
import { common } from '@kit.AbilityKit'
import { ClientState } from '../core/FullClient'
import { Action } from '../core/ClientAction'
import { ChatThread, ChatMessage, ChatSearchHit, ChatSearchSession, ChatReaction, ScheduledChat, chatLinkPreview, searchChats, visibleMessages, visibleMedia } from '../core/Chats'
import { VoiceHistory, voiceScope } from '../platform/VoiceHistory'
import { VoiceMessage } from '../core/VoiceOutbox'
import { MediaPanel } from './MediaPanel'
import { MediaStudio } from './MediaStudio'
import { VoicePanel } from './VoicePanel'

@Component
export struct ChatPane {
  @Prop @Watch('stateChanged') state: ClientState = new ClientState()
  @Prop page: string = ''
  @Prop target: string = ''
  @Prop focusId: string = ''
  @Prop busy: boolean = false
  send: (a: Action) => Promise<boolean> = async () => false
  go: (page: string, target: string, focusId: string) => void = () => {}
  @State private query: string = ''
  @State private hits: ChatSearchHit[] = []
  @State private archived: boolean = false
  @State private unreadOnly: boolean = false
  @State private selected: string[] = []
  lookup: (url: string) => Promise<string> = async () => ''
  @State private pageTitle: string = ''
  private previewId: number = 0
  private async resolvePreview(text: string): Promise<void> {
    const id = ++this.previewId
    this.pageTitle = ''
    const url = chatLinkPreview(text).split('\n')[1]
    if (!url) return
    try {
      const title = await this.lookup(url)
      if (id === this.previewId && this.active && this.draft === text) this.pageTitle = title
    } catch {
      // The local address summary remains available offline.
    }
  }
  @State private draft: string = ''
  @State private detail: string = ''
  @State private tool: string = ''
  @State private edit: string = ''
  @State private forward: string = ''
  @State private pollQuestion: string = ''
  @State private pollChoices: string = ''
  @State private scheduleMinutes: string = '60'
  @State private notice: string = ''
  @State private waiting: boolean = false
  @State private voice: VoiceMessage[] = []
  @State private replay: string = ''
  @State private revealedUri: string = ''

  @State private peerId: string = ''
  @State private peerText: string = ''
  @State private peerMedia: string = ''
  @State private peerViewOnce: boolean = false
  @State private composeViewOnce: boolean = false
  private sequence: number = 0
  private voiceGeneration: number = 0
  private active: boolean = false
  private searchSession: ChatSearchSession = new ChatSearchSession()
  private draftSaving: boolean = false
  private pendingDraft: string = ''
  private draftVersion: number = 0
  private messageScroller: Scroller = new Scroller()

  aboutToAppear(): void {
    this.active = true
    for (const row of this.state.chats.drafts) if (row.thread === this.target) this.draft = row.text
    if (this.page === 'thread') this.refreshVoice()
    if (this.focusId) {
      setTimeout(() => { if (this.active) this.messageScroller.scrollToIndex(this.focusIndex()) }, 100)
    }
  }

  aboutToDisappear(): void { this.active = false; this.voiceGeneration++; this.searchSession.cancel() }

  private stateChanged(): void { if (this.query) this.runSearch(this.query) }

  private async runSearch(query: string): Promise<void> {
    const owner = this.state.owner
    const revision = this.state.rev
    const request = this.searchSession.begin(owner, query)
    if (!query.trim()) { this.hits = []; return }
    await Promise.resolve()
    const hits = searchChats(this.state, query, Date.now())
    if (this.active && owner === this.state.owner && revision === this.state.rev &&
      this.searchSession.accepts(owner, query, request)) this.hits = hits
  }

  private focusIndex(): number {
    const rows = visibleMessages(this.state, this.target, Date.now())
    for (let i = 0; i < rows.length; i++) if (rows[i].id === this.focusId) return i
    return 0
  }

  private async refreshVoice(): Promise<void> {
    const generation = ++this.voiceGeneration
    const owner = this.state.owner
    const target = this.target
    try {
      const scope = await voiceScope(target)
      if (!this.active || generation !== this.voiceGeneration || owner !== this.state.owner || target !== this.target) return
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      this.voice = new VoiceHistory(context.filesDir, scope).read()
    } catch (e) { if (generation === this.voiceGeneration) this.voice = [] }
  }

  private newId(): string {
    this.sequence++
    return this.state.owner + ':' + Date.now() + ':' + this.state.rev + ':' + this.sequence
  }

  private async act(a: Action): Promise<boolean> {
    if (this.waiting || this.busy) return false
    this.waiting = true
    const owner = this.state.owner
    const target = this.target
    let ok = false
    try { ok = await this.send(a) }
    catch (e) { this.notice = (e as Error).message }
    if (this.active && owner === this.state.owner && target === this.target) {
      if (!ok && !this.notice) this.notice = 'Action failed; previous state retained'
      if (ok) this.notice = ''
      this.waiting = false
    }
    return ok
  }

  private thread(): ChatThread | null {
    for (const row of this.state.chats.threads) if (row.id === this.target) return row
    return null
  }

  private isGroup(): boolean {
    for (const row of this.state.people.groups) if (row.id === this.target) return true
    return false
  }

  private chosen(): ChatMessage | null {
    for (const row of this.state.chats.messages) if (row.thread === this.target && row.id === this.detail) return row
    return null
  }

  private preview(thread: ChatThread): string {
    for (const row of this.state.chats.drafts) if (row.thread === thread.id && row.text) return 'Draft: ' + row.text
    let message: ChatMessage | null = null
    for (const row of this.state.chats.messages) {
      if (row.thread !== thread.id || row.deletedForMe || row.expiresAt > 0 && row.expiresAt <= Date.now()) continue
      if (!message || row.at > message.at) message = row
    }
    if (!message) return 'No messages yet'
    if (message.deletedForAll) return 'Message deleted'
    if (message.viewOnce && message.viewed) return 'View-once media opened'
    if (message.poll) return 'Poll: ' + message.poll.question
    return message.body || (message.media ? 'Media attachment' : 'Message')
  }

  private unread(thread: ChatThread): number {
    let count = 0
    for (const row of this.state.chats.messages) {
      if (row.thread === thread.id && row.author !== this.state.owner && row.at > thread.readThrough &&
        !row.deletedForMe && (!row.expiresAt || row.expiresAt > Date.now())) count++
    }
    return count
  }

  private listThreads(): ChatThread[] {
    const result: ChatThread[] = []
    for (const row of this.state.chats.threads) {
      if (row.archived !== this.archived || this.unreadOnly && this.unread(row) === 0) continue
      result.push(row)
    }
    result.sort((a: ChatThread, b: ChatThread): number => {
      if (a.pinned !== b.pinned) return a.pinned ? -1 : 1
      if (a.lastAt !== b.lastAt) return b.lastAt - a.lastAt
      return a.title.localeCompare(b.title)
    })
    return result
  }

  private selectedContains(id: string): boolean { return this.selected.includes(id) }

  private toggleSelect(id: string): void {
    const next: string[] = []
    for (const old of this.selected) if (old !== id) next.push(old)
    if (next.length === this.selected.length) next.push(id)
    this.selected = next
  }

  private async batch(kind: string, value: number = 0): Promise<void> {
    if (!this.selected.length) return
    if (await this.act(new Action(kind, '', '', '', '', value, this.selected.slice()))) this.selected = []
  }

  private async sendText(): Promise<void> {
    const text = this.draft.trim()
    if (!text || !this.thread()) return
    const id = this.newId()
    if (await this.act(new Action('chat.send', this.target, id, text, '', 0, [this.pageTitle]))) this.draft = ''
  }

  private async saveDraft(text: string): Promise<void> {
    this.draft = text
    this.resolvePreview(text)
    this.pendingDraft = text
    this.draftVersion++
    if (this.draftSaving) return
    this.draftSaving = true
    const owner = this.state.owner
    const thread = this.target
    while (owner === this.state.owner && thread === this.target) {
      const version = this.draftVersion
      const value = this.pendingDraft
      const ok = await this.send(new Action('chat.draft', thread, '', value))
      if (!ok && version === this.draftVersion) this.notice = 'Draft could not be saved'
      if (version === this.draftVersion) break
    }
    this.draftSaving = false
  }

  private async confirmDelete(thread: string): Promise<void> {
    this.getUIContext().showAlertDialog({
      title: 'Delete conversation?', message: 'Messages and draft will be removed from this account.',
      primaryButton: { value: 'Cancel', action: () => {} },
      secondaryButton: { value: 'Delete', action: () => { this.act(new Action('chat.delete', thread)) } }
    })
  }

  private async choosePeerMedia(): Promise<void> {
    const owner = this.state.owner
    const target = this.target
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      const options = new picker.DocumentSelectOptions()
      options.maxSelectNumber = 1
      const selected = await new picker.DocumentViewPicker(context).select(options)
      if (this.active && this.target === target && this.state.owner === owner && selected.length) this.peerMedia = selected[0]
    } catch { this.notice = 'Photo selection cancelled' }
  }

  private async sendMedia(text: string, uri: string): Promise<void> {
    if (uri) {
      if (await this.act(new Action('chat.send', this.target, this.newId(), text, uri, this.composeViewOnce ? 1 : 0))) {
        this.tool = ''; this.composeViewOnce = false
      }
    } else {
      this.draft += text
      await this.saveDraft(this.draft)
      this.tool = ''
    }
  }

  private async schedule(): Promise<void> {
    const minutes = Number(this.scheduleMinutes)
    if (!Number.isSafeInteger(minutes) || minutes < 1 || minutes > 10080) { this.notice = 'Choose 1–10080 minutes'; return }
    if (await this.act(new Action('chat.schedule', this.target, this.newId(), this.draft.trim(), '', Date.now() + minutes * 60000))) {
      this.draft = ''; this.tool = ''
    }
  }

  private async createPoll(): Promise<void> {
    const choices: string[] = []
    for (const item of this.pollChoices.split('\n')) if (item.trim()) choices.push(item.trim())
    if (await this.act(new Action('chat.poll', this.target, this.newId(), this.pollQuestion.trim(), '', 0, choices))) {
      this.tool = ''; this.pollQuestion = ''; this.pollChoices = ''
    }
  }

  @Builder
  private highlight(value: string, query: string) {
    if (!query || value.toLocaleLowerCase().indexOf(query.toLocaleLowerCase()) < 0) {
      Text(value).maxLines(2)
    } else {
      Text() {
        Span(value.substring(0, value.toLocaleLowerCase().indexOf(query.toLocaleLowerCase())))
        Span(value.substring(value.toLocaleLowerCase().indexOf(query.toLocaleLowerCase()), value.toLocaleLowerCase().indexOf(query.toLocaleLowerCase()) + query.length)).fontColor('#2455B7').fontWeight(FontWeight.Bold)
        Span(value.substring(value.toLocaleLowerCase().indexOf(query.toLocaleLowerCase()) + query.length))
      }.maxLines(2)
    }
  }

  @Builder
  private chatList() {
    Column({ space: 8 }) {
      TextInput({ text: this.query, placeholder: 'Search contacts, groups and messages' }).width('100%')
        .onChange((value: string) => { this.query = value; this.runSearch(value) })
      if (!this.query) {
        Row({ space: 8 }) {
          Button(this.archived ? 'All chats' : 'Archived').onClick(() => { this.archived = !this.archived; this.selected = [] })
          Button(this.unreadOnly ? 'All' : 'Unread').onClick(() => { this.unreadOnly = !this.unreadOnly })
          Button('Note to Self').onClick(() => this.go('thread', 'self', ''))
        }.width('100%')
        if (this.selected.length) {
          Button('Delete ' + this.selected.length + ' selected').onClick(() => {
            AlertDialog.show({ title: 'Delete selected conversations?', message: 'Remove these conversations and their drafts?',
              primaryButton: { value: 'Cancel', action: () => {} },
              secondaryButton: { value: 'Delete', action: () => { this.batch('chat.batch.delete') } } })
          })
          Row({ space: 6 }) {
            Button('Read').onClick(() => this.batch('chat.batch.read'))
            Button('Mute').onClick(() => this.batch('chat.batch.mute', 1))
            Button('Archive').onClick(() => this.batch('chat.batch.archive', 1))
            Button('Pin').onClick(() => this.batch('chat.batch.pin', 1))
            Button('Clear').onClick(() => { this.selected = [] })
          }.width('100%')
        }
        Scroll() {
          Column({ space: 6 }) {
            ForEach(this.listThreads(), (row: ChatThread) => {
              Column({ space: 5 }) {
                Row({ space: 8 }) {
                  if (this.selected.length) {
                    Checkbox({ name: row.id, group: 'chat-select' }).select(this.selectedContains(row.id))
                      .onChange(() => this.toggleSelect(row.id))
                  }
                  Text(row.title).fontSize(18).fontWeight(FontWeight.Medium).layoutWeight(1)
                  if (row.pinned) Text('Pinned').fontSize(11).fontColor('#2455B7')
                  if (row.muted) Text('Muted').fontSize(11)
                  if (this.unread(row)) Text('' + this.unread(row)).fontColor('#2455B7')
                }.width('100%')
                Text(this.preview(row)).fontSize(13).fontColor('#566273').maxLines(2).width('100%')
                Scroll() {
                Row({ space: 5 }) {
                  Button('Open').fontSize(11).onClick(() => this.go('thread', row.id, ''))
                  Button(row.pinned ? 'Unpin' : 'Pin').fontSize(11).onClick(() => this.act(new Action('chat.pin', row.id, '', '', '', row.pinned ? 0 : 1)))
                  Button(row.archived ? 'Restore' : 'Archive').fontSize(11).onClick(() => this.act(new Action('chat.archive', row.id, '', '', '', row.archived ? 0 : 1)))
                  Button(row.muted ? 'Unmute' : 'Mute').fontSize(11).onClick(() => this.act(new Action('chat.mute', row.id, '', '', '', row.muted ? 0 : 1)))
                  Button('Read').fontSize(11).onClick(() => this.act(new Action('chat.read', row.id)))
                  Button('Delete').fontSize(11).onClick(() => this.confirmDelete(row.id))
                }
                }.scrollable(ScrollDirection.Horizontal).width('100%')
              }.alignItems(HorizontalAlign.Start).padding(10).width('100%').backgroundColor(this.selectedContains(row.id) ? '#E4EDFF' : '#F3F6FC')
                .gesture(GestureGroup(GestureMode.Exclusive,
                  LongPressGesture().onAction(() => this.toggleSelect(row.id)),
                  PanGesture({ direction: PanDirection.Horizontal, distance: 25 }).onActionEnd((event: GestureEvent) => {
                    if (event.offsetX < -40) this.act(new Action('chat.archive', row.id, '', '', '', row.archived ? 0 : 1))
                    if (event.offsetX > 40) this.act(new Action('chat.read', row.id))
                  })))
            }, (row: ChatThread) => row.id + ':' + this.state.rev.toString())
          }.width('100%')
        }.layoutWeight(1).width('100%')
        if (!this.state.remote) {
          Text('Controlled peer request').fontSize(12).fontColor('#8C6315')
          Row({ space: 5 }) {
            TextInput({ text: this.peerId, placeholder: 'New peer ID' }).layoutWeight(1)
              .onChange((value: string) => { this.peerId = value })
            Button('Open request').onClick(async () => {
              const id = this.peerId.trim()
              if (!id || id === 'self') return
              if (await this.act(new Action('chat.request.open', id))) this.go('thread', id, '')
            })
          }
        }
      } else {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.hits, (hit: ChatSearchHit) => {
              Column({ space: 3 }) {
                Text(hit.kind === 'message' ? 'Message in ' + hit.title : 'Conversation').fontSize(12).fontColor('#566273')
                this.highlight(hit.kind === 'message' ? hit.body : hit.title, this.query)
              }.alignItems(HorizontalAlign.Start).padding(12).width('100%').backgroundColor('#F3F6FC')
                .onClick(() => this.go('thread', hit.thread, hit.id))
            }, (hit: ChatSearchHit) => hit.kind + ':' + hit.thread + ':' + hit.id)
          }.width('100%')
        }.layoutWeight(1)
      }
    }.width('100%').height('100%').padding(12)
  }

  @Builder
  private detailSheet(row: ChatMessage) {
    Column({ space: 7 }) {
      Text('Message details').fontSize(18).fontWeight(FontWeight.Medium)
      Text(row.deletedForAll ? 'Message deleted' : row.viewOnce && row.viewed ? 'View-once media opened' : row.body || 'Media').maxLines(3)
      Text('Status: ' + row.status + ' · ' + new Date(row.at).toLocaleString()).fontSize(12)
      if (row.quoteId) Text('Reply to ' + row.quoteAuthor + ': ' + row.quoteBody).fontSize(12)
      if (row.edited.length) {
        Text('Edit history').fontWeight(FontWeight.Medium)
        ForEach(row.edited, (old: string, index: number) => { Text((index + 1) + '. ' + old).fontSize(12) }, (old: string, index: number) => '' + index)
      }
      if (row.reactions.length) {
        Text('Reactions').fontWeight(FontWeight.Medium)
        ForEach(row.reactions, (reaction: ChatReaction) => { Text(reaction.emoji + ' · ' + reaction.author) },
          (reaction: ChatReaction) => reaction.author + reaction.emoji)
      }
      if (row.poll) {
        Text(row.poll.question)
        ForEach(row.poll.options, (option: string) => {
          Button(option + ' · ' + this.votes(row, option)).onClick(() => this.act(new Action('chat.vote', this.target, row.id, option)))
        }, (option: string) => option)
      }
      if (!row.deletedForAll && !row.deletedForMe) {
        Row({ space: 5 }) {
          Button('Reply').onClick(() => { this.tool = 'reply'; this.edit = '' })
          if (!row.viewOnce) Button('Forward').onClick(() => { this.tool = 'forward' })
          Button('React 😀').onClick(() => this.act(new Action('chat.react', this.target, row.id, '😀')))
          Button('Unreact').onClick(() => this.act(new Action('chat.unreact', this.target, row.id, '😀')))
        }.width('100%')
        Row({ space: 5 }) {
          if (row.author === this.state.owner && !row.media && !row.poll) Button('Edit').onClick(() => { this.tool = 'edit'; this.edit = row.body })
          Button(row.pinned ? 'Unpin' : 'Pin').onClick(() => this.act(new Action('chat.message.pin', this.target, row.id, '', '', row.pinned ? 0 : 1)))
          Button(row.starred ? 'Unstar' : 'Star').onClick(() => this.act(new Action('chat.message.star', this.target, row.id, '', '', row.starred ? 0 : 1)))
        }.width('100%')
      }
      Row({ space: 5 }) {
        Button('Delete for me').onClick(() => this.act(new Action('chat.delete.me', this.target, row.id)))
        if (row.author === this.state.owner && !row.deletedForAll) Button('Delete for everyone').onClick(() => this.act(new Action('chat.delete.all', this.target, row.id)))
        Button('Close').onClick(() => { this.detail = ''; this.tool = '' })
      }.width('100%')
      if (this.tool === 'reply' || this.tool === 'edit') {
        TextInput({ text: this.edit, placeholder: this.tool === 'reply' ? 'Reply' : 'Edit message' })
          .onChange((value: string) => { this.edit = value })
        Button('Save').onClick(async () => {
          const kind = this.tool === 'reply' ? 'chat.reply' : 'chat.edit'
          const id = kind === 'chat.reply' ? this.newId() : row.id
          const extra = kind === 'chat.reply' ? row.id : ''
          if (await this.act(new Action(kind, this.target, id, this.edit, extra))) this.tool = ''
        })
      }
      if (this.tool === 'forward') {
        TextInput({ text: this.forward, placeholder: 'Destination thread ID' }).onChange((value: string) => { this.forward = value })
        Button('Forward copy').onClick(async () => {
          if (await this.act(new Action('chat.forward', this.forward.trim(), this.newId(), row.body, row.media, 0, [row.id, this.target]))) this.tool = ''
        })
      }
    }.padding(10).width('100%').backgroundColor('#E7EEFA')
  }

  private votes(row: ChatMessage, option: string): number {
    let count = 0
    if (row.poll) for (const vote of row.poll.votes) if (vote.option === option) count++
    return count
  }

  private viewerIndex(): number {
    const rows = visibleMedia(this.state, this.target, Date.now())
    for (let i = 0; i < rows.length; i++) if (rows[i].id === this.detail) return i
    return 0
  }

  @Builder
  private threadView() {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text(this.thread()?.title || this.target).fontSize(19).fontWeight(FontWeight.Medium).layoutWeight(1)
        Button('Call').onClick(() => this.go('call', this.target, ''))
        Button('Info').onClick(() => this.go(this.isGroup() ? 'group' : 'contacts', this.target, ''))
        Button('Theme').onClick(() => this.go('appearance', this.target, ''))
      }.width('100%')
      if (this.thread()?.request === 'pending') {
        Text('Message request · accept before replying').fontColor('#9B5818')
        Row({ space: 6 }) {
          Button('Accept').onClick(() => this.act(new Action('chat.request.accept', this.target)))
          Button('Delete').onClick(() => this.act(new Action('chat.request.delete', this.target)))
          Button('Block').onClick(() => this.act(new Action('chat.request.block', this.target)))
        }
      }
      Row({ space: 6 }) {
        Button('Pinned').onClick(() => { this.tool = this.tool === 'pinned' ? '' : 'pinned' })
        Button('Starred').onClick(() => { this.tool = this.tool === 'starred' ? '' : 'starred' })
        Button('Media').onClick(() => { this.tool = 'viewer' })
        Button('Timer').onClick(() => { this.tool = 'timer' })
      }
      if (this.focusId) Text('Jumped to message ' + this.focusId).fontColor('#2455B7')
      if (this.tool === 'pinned' || this.tool === 'starred') {
        ForEach(visibleMessages(this.state, this.target, Date.now()), (row: ChatMessage) => {
          if (this.tool === 'pinned' && row.pinned || this.tool === 'starred' && row.starred) {
            Button(row.body || 'Media').onClick(() => { this.detail = row.id; this.tool = '' })
          }
        }, (row: ChatMessage) => row.id + ':' + this.state.rev.toString())
      }
      if (this.tool === 'timer') {
        Row({ space: 5 }) {
          Button('Off').onClick(() => this.act(new Action('chat.timer', this.target, '', '', '', 0)))
          Button('30 s').onClick(() => this.act(new Action('chat.timer', this.target, '', '', '', 30000)))
          Button('1 day').onClick(() => this.act(new Action('chat.timer', this.target, '', '', '', 86400000)))
        }
      }
      List({ scroller: this.messageScroller, space: 7 }) {
          ForEach(visibleMessages(this.state, this.target, Date.now()), (row: ChatMessage) => {
            ListItem() {
            Column({ space: 3 }) {
              if (row.quoteId) Text('↳ ' + row.quoteAuthor + ': ' + row.quoteBody).fontSize(12).fontColor('#516179')
              Text(row.author === this.state.owner ? 'You' : row.author).fontSize(11).fontColor('#516179')
              if (row.deletedForAll) Text('Message deleted').fontColor('#68768A')
              else if (row.poll) Text('Poll: ' + row.poll.question)
              else if (row.viewOnce && row.viewed) Text('View-once media opened')
              else {
                if (row.body) Text(row.body).fontSize(16)
                if (row.pendingMedia) {
                  Button('Download media').onClick(() => { this.act(new Action('chat.download', this.target, row.id)) })
                } else if (row.media) {
                  Button(row.viewOnce ? 'Open once' : 'Open media').onClick(() => {
                    if (row.viewOnce) {
                      this.act(new Action('chat.view', this.target, row.id)).then((ok: boolean) => {
                        if (ok && this.active && this.target === row.thread) this.revealedUri = row.media
                      })
                    }
                    else { this.detail = row.id; this.tool = 'viewer' }
                  })
                }
                if (row.preview) Text(row.preview).fontSize(12).fontColor('#2455B7')
              }
              if (row.reactions.length) Text('Reactions: ' + row.reactions.length).fontSize(12)
            }.padding(10).width('100%').backgroundColor(row.id === this.focusId ? '#DDE9FF' : '#F2F5FA')
              .onClick(() => { this.detail = row.id; this.tool = '' })
            }
          }, (row: ChatMessage) => row.id + ':' + this.state.rev.toString())
          ForEach(this.state.chats.scheduled, (row: ScheduledChat) => {
            if (row.thread === this.target && row.status === 'pending') {
              ListItem() { Text('Scheduled: ' + row.body + ' · ' + new Date(row.due).toLocaleString()).fontColor('#596476') }
            }
          }, (row: ScheduledChat) => row.id)
          ForEach(this.voice, (row: VoiceMessage) => {
            ListItem() { Button('Voice note · ' + row.status).onClick(() => { this.replay = row.envelope.clientId; this.tool = 'voice' }) }
          }, (row: VoiceMessage) => row.envelope.clientId)
      }.layoutWeight(1).width('100%')
      if (this.detail && this.chosen()) this.detailSheet(this.chosen() as ChatMessage)
      if (this.tool === 'viewer') this.mediaViewer()
      if (this.revealedUri) {
        Image(this.revealedUri).width('100%').height(180).objectFit(ImageFit.Contain)
        Button('Close view-once media').onClick(() => { this.revealedUri = '' })
      }
      if (this.tool === 'poll') {
        TextInput({ text: this.pollQuestion, placeholder: 'Poll question' }).onChange((value: string) => { this.pollQuestion = value })
        TextArea({ text: this.pollChoices, placeholder: 'One option per line' }).height(80).onChange((value: string) => { this.pollChoices = value })
        Button('Create poll').onClick(() => this.createPoll())
      }
      if (this.tool === 'schedule') {
        TextInput({ text: this.scheduleMinutes, placeholder: 'Minutes from now' }).type(InputType.Number)
          .onChange((value: string) => { this.scheduleMinutes = value })
        Button('Schedule').onClick(() => this.schedule())
      }
      TextInput({ text: this.draft, placeholder: 'Message' }).layoutWeight(0).width('100%')
        .onChange((value: string) => { this.saveDraft(value) })
      if (chatLinkPreview(this.draft)) Text((this.pageTitle ? this.pageTitle + ' · ' : 'Link preview: ') + chatLinkPreview(this.draft)).fontSize(12).fontColor('#2455B7')
      if (this.state.settings.sealed) Text('Sealed sender enabled').fontSize(11).fontColor('#596476')
      Row({ space: 5 }) {
        Toggle({ type: ToggleType.Checkbox, isOn: this.composeViewOnce }).onChange((value: boolean) => { this.composeViewOnce = value })
        Text('View once for next media').fontSize(12)
      }
      Row({ space: 5 }) {
        Button('Send').enabled(!this.waiting && !this.busy && !!this.draft.trim() && this.thread()?.request !== 'pending')
          .onClick(() => this.sendText())
        Button('Media').onClick(() => { this.tool = 'media' })
        Button('Editor').onClick(() => { this.tool = 'studio' })
        Button('Voice').onClick(() => { this.replay = ''; this.tool = 'voice' })
        Button('Poll').onClick(() => { this.tool = 'poll' })
        Button('Later').onClick(() => { this.tool = 'schedule' })
      }.width('100%')
      if (!this.state.remote) {
        Column({ space: 4 }) {
          Text('Controlled peer input').fontSize(12).fontColor('#8C6315')
          TextInput({ text: this.peerText, placeholder: 'Incoming text' }).onChange((value: string) => { this.peerText = value })
          Button(this.peerMedia ? 'Change incoming photo' : 'Choose incoming photo').onClick(() => this.choosePeerMedia())
          Row({ space: 5 }) {
            Toggle({ type: ToggleType.Checkbox, isOn: this.peerViewOnce }).onChange((value: boolean) => { this.peerViewOnce = value })
            Text('View once').fontSize(12)
          }
          Row({ space: 5 }) {
          Button('Receive').onClick(() => this.act(new Action('chat.receive', this.target, this.newId(), this.peerText, this.target,
            this.peerViewOnce ? 1 : 0, this.peerMedia ? [this.peerMedia] : [])))
          Button('Read receipt').onClick(() => {
            const row = this.chosen()
            if (row) this.act(new Action('chat.receipt', this.target, row.id, 'read'))
          })
          }
        }
      }
    }.width('100%').height('100%').padding(10)
  }

  @Builder
  private mediaViewer() {
    Column({ space: 5 }) {
      Text('Conversation media').fontWeight(FontWeight.Medium)
      Swiper() {
        ForEach(visibleMedia(this.state, this.target, Date.now()), (row: ChatMessage) => {
          Column() {
            if (row.media) {
              Image(row.media).width('100%').height(180).objectFit(ImageFit.Contain)
            } else {
              Button('Download media').onClick(() => { this.act(new Action('chat.download', this.target, row.id)) })
            }
            Text(row.body || 'Media').fontSize(12)
          }.width('100%')
        }, (row: ChatMessage) => row.id + ':' + this.state.rev.toString())
      }.height(210).loop(false).index(this.viewerIndex())
      Button('Close viewer').onClick(() => { this.tool = '' })
    }.padding(8).width('100%').backgroundColor('#E7EEFA')
  }

  build() {
    if (this.page === 'chats') {
      this.chatList()
    } else if (this.page === 'thread') {
      if (this.tool === 'media') {
        MediaPanel({ onBack: () => { this.tool = '' }, onPick: (text: string, uri: string) => { this.sendMedia(text, uri) } })
      } else if (this.tool === 'studio') {
        MediaStudio({ conversation: this.state.owner + ':' + this.target,
          onBack: () => { this.tool = '' }, onExport: (uri: string) => { this.sendMedia('', uri) } })
      } else if (this.tool === 'voice') {
        VoicePanel({ conversation: this.target, replayId: this.replay, onBack: () => { this.tool = ''; this.refreshVoice() } })
      } else {
        this.threadView()
      }
    } else {
      Text('Conversation unavailable')
    }
  }
}


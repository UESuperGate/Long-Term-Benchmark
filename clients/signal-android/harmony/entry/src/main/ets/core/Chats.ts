import type { ClientState } from './FullClient'
import { Action } from './ClientAction'
import { seedPeople, applyPeople, canPost, isBlocked } from './People'

export class ChatThread {
  id: string = ''
  title: string = ''
  muted: boolean = false
  pinned: boolean = false
  archived: boolean = false
  readThrough: number = 0
  timer: number = 0
  request: string = ''
  lastAt: number = 0
}

export class ChatMessage {
  id: string = ''
  thread: string = ''
  body: string = ''
  media: string = ''
  pendingMedia: string = ''
  author: string = ''
  at: number = 0
  expiresAt: number = 0
  quoteId: string = ''
  quoteBody: string = ''
  quoteAuthor: string = ''
  forwardId: string = ''
  edited: string[] = []
  reactions: ChatReaction[] = []
  deletedForMe: boolean = false
  deletedForAll: boolean = false
  viewOnce: boolean = false
  viewed: boolean = false
  pinned: boolean = false
  starred: boolean = false
  status: string = 'sent'
  preview: string = ''
  poll: ChatPoll | null = null
}

export class ChatReaction {
  emoji: string = ''
  author: string = ''
}

export class ChatPoll {
  question: string = ''
  options: string[] = []
  votes: ChatVote[] = []
}

export class ChatVote {
  option: string = ''
  author: string = ''
}

export class ChatDraft {
  thread: string = ''
  text: string = ''
}

export class ScheduledChat {
  id: string = ''
  thread: string = ''
  body: string = ''
  media: string = ''
  due: number = 0
  status: string = 'pending'
}

export class ChatState {
  threads: ChatThread[] = []
  messages: ChatMessage[] = []
  drafts: ChatDraft[] = []
  scheduled: ScheduledChat[] = []
  operations: string[] = []
}

function threadIn(s: ClientState, id: string): ChatThread {
  for (const row of s.chats.threads) if (row.id === id) return row
  throw new Error('Conversation unavailable')
}

function messageIn(s: ClientState, thread: string, id: string): ChatMessage {
  for (const row of s.chats.messages) if (row.thread === thread && row.id === id) return row
  throw new Error('Message unavailable')
}

function draftIn(s: ClientState, thread: string): ChatDraft {
  for (const row of s.chats.drafts) if (row.thread === thread) return row
  const row = new ChatDraft()
  row.thread = thread
  s.chats.drafts.push(row)
  return row
}

function unseenOperation(s: ClientState, id: string): boolean {
  if (!id) throw new Error('Operation ID required')
  for (const old of s.chats.operations) if (old === id) return false
  s.chats.operations.push(id)
  return true
}

function operationId(s: ClientState, a: Action, now: number): string {
  if (a.id) return a.id
  return s.owner + ':' + now + ':' + s.rev + ':' + s.chats.messages.length + ':' + s.chats.scheduled.length
}

export function chatLinkPreview(body: string): string {
  const parts = body.split(' ')
  for (const part of parts) {
    const value = part.trim()
    if (/^https?:\/\/[a-z0-9.-]+(?:[/?#]|$)/i.test(value)) {
      const host = value.split('/')[2]
      const path = value.split('?')[0].split('#')[0].split('/')
      const title = path.length > 3 ? path[path.length - 1].replace(/[-_]/g, ' ') : ''
      return (title || 'Web page') + ' · ' + host + '\n' + value
    }
  }
  return ''
}

function writable(s: ClientState, thread: string): void {
  if (!thread || !canPost(s, thread) || isBlocked(s, thread)) throw new Error('Cannot send to this conversation')
  const row = threadIn(s, thread)
  if (row.request && row.request !== 'accepted') throw new Error('Accept the message request first')
}

function readable(s: ClientState, thread: string): boolean {
  if (isBlocked(s, thread)) return false
  for (const group of s.people.groups) if (group.id === thread) return !group.blocked && group.members.includes(s.owner)
  return true
}

export function ensureChat(s: ClientState, id: string, title: string): void {
  if (!id || !title) throw new Error('Conversation ID and title required')
  for (const row of s.chats.threads) {
    if (row.id === id) { row.title = title; return }
  }
  const row = new ChatThread()
  row.id = id
  row.title = title
  s.chats.threads.push(row)
}

export function clearMedia(s: ClientState, thread: string): void {
  for (const row of s.chats.messages) {
    if (row.thread === thread) { row.media = ''; row.pendingMedia = ''; row.viewed = true }
  }
}

export function visibleMedia(s: ClientState, thread: string, now: number): ChatMessage[] {
  const result: ChatMessage[] = []
  if (!readable(s, thread)) return result
  for (const row of s.chats.messages) {
    if (row.thread === thread && row.media && !row.deletedForMe && !row.deletedForAll &&
      (!row.expiresAt || row.expiresAt > now) && !row.viewOnce) result.push(row)
  }
  return result
}

export function visibleMessages(s: ClientState, thread: string, now: number): ChatMessage[] {
  const result: ChatMessage[] = []
  if (!readable(s, thread)) return result
  for (const row of s.chats.messages) {
    if (row.thread === thread && !row.deletedForMe && (!row.expiresAt || row.expiresAt > now)) result.push(row)
  }
  return result
}

export function outgoingReady(s: ClientState, thread: string, now: number): ChatMessage[] {
  const result: ChatMessage[] = []
  for (const row of s.chats.messages) {
    if (row.thread === thread && row.author === s.owner && row.status !== 'pending' && !row.deletedForMe &&
      !row.deletedForAll && (!row.expiresAt || row.expiresAt > now)) result.push(row)
  }
  return result
}

export class ChatSearchHit {
  thread: string = ''
  id: string = ''
  kind: string = ''
  title: string = ''
  body: string = ''
}

export class ChatSearchSession {
  private generation: number = 0
  private owner: string = ''
  private query: string = ''

  begin(owner: string, query: string): number {
    this.generation++
    this.owner = owner
    this.query = query
    return this.generation
  }

  accepts(owner: string, query: string, generation: number): boolean {
    return generation === this.generation && owner === this.owner && query === this.query
  }

  cancel(): void { this.generation++; this.owner = ''; this.query = '' }
}

export function searchChats(s: ClientState, query: string, now: number): ChatSearchHit[] {
  const result: ChatSearchHit[] = []
  const q = query.trim().toLocaleLowerCase()
  if (!q) return result
  for (const row of s.chats.threads) {
    if (!readable(s, row.id)) continue
    if (row.title.toLocaleLowerCase().includes(q)) {
      const hit = new ChatSearchHit()
      hit.thread = row.id; hit.kind = 'thread'; hit.title = row.title
      result.push(hit)
    }
  }
  for (const row of s.chats.messages) {
    if (row.deletedForMe || row.deletedForAll || (row.expiresAt && row.expiresAt <= now) ||
      (row.viewOnce && row.viewed) || !readable(s, row.thread) || !row.body.toLocaleLowerCase().includes(q)) continue
    const hit = new ChatSearchHit()
    hit.thread = row.thread; hit.id = row.id; hit.kind = 'message'; hit.body = row.body
    for (const thread of s.chats.threads) if (thread.id === row.thread) hit.title = thread.title
    result.push(hit)
  }
  return result
}

export function tickChats(s: ClientState, now: number): void {
  const kept: ChatMessage[] = []
  for (const row of s.chats.messages) if (!row.expiresAt || row.expiresAt > now) kept.push(row)
  for (const m of kept) if (m.quoteId && !kept.some(source => source.id === m.quoteId && source.thread === m.thread)) m.quoteBody = ''
  s.chats.messages = kept
  // Due rows remain pending until the gateway has acknowledged encrypted delivery.
}

export function applyChat(s: ClientState, a: Action, now: number): void {
  if (!s.owner) throw new Error('Account unavailable')
  if (a.kind === 'chat.ensure') { ensureChat(s, a.target, a.text); return }
  if (a.kind === 'chat.draft') { threadIn(s, a.target); draftIn(s, a.target).text = a.text; return }
  if (a.kind === 'chat.send' || a.kind === 'chat.forward') {
    writable(s, a.target)
    if (!a.text.trim() && !a.extra) throw new Error('Message is empty')
    if (a.kind === 'chat.forward') {
      if (a.items.length < 2) throw new Error('Forward source required')
      const source = messageIn(s, a.items[1], a.items[0])
      if (source.deletedForMe || source.deletedForAll || source.viewOnce ||
        source.expiresAt > 0 && source.expiresAt <= now || isBlocked(s, source.thread) ||
        source.body !== a.text || source.media !== a.extra) throw new Error('Forward source unavailable')
    }
    const id = operationId(s, a, now)
    if (!unseenOperation(s, id)) return
    const row = new ChatMessage()
    row.id = id; row.thread = a.target; row.body = a.text; row.media = a.extra; row.author = s.owner; row.at = now
    row.preview = chatLinkPreview(a.text)
    if (row.preview && a.kind === 'chat.send' && a.items.length && a.items[0]) row.preview = a.items[0].slice(0, 160) + ' · ' + row.preview
    row.viewOnce = a.value === 1 && !!a.extra
    const thread = threadIn(s, a.target)
    row.expiresAt = thread.timer > 0 ? now + thread.timer : 0
    if (a.kind === 'chat.forward') row.forwardId = a.items.length > 0 ? a.items[0] : ''
    s.chats.messages.push(row)
    thread.lastAt = now
    draftIn(s, a.target).text = ''
    return
  }
  if (a.kind === 'chat.reply') {
    writable(s, a.target)
    if (!a.text.trim()) throw new Error('Reply is empty')
    const source = messageIn(s, a.target, a.extra)
    if (source.deletedForMe || source.deletedForAll || source.expiresAt > 0 && source.expiresAt <= now ||
      source.viewOnce && source.viewed) throw new Error('Reply source unavailable')
    const id = operationId(s, a, now)
    if (!unseenOperation(s, id)) return
    const row = new ChatMessage()
    row.id = id; row.thread = a.target; row.body = a.text; row.author = s.owner; row.at = now
    row.preview = chatLinkPreview(a.text)
    row.quoteId = source.id; row.quoteBody = source.body; row.quoteAuthor = source.author
    const thread = threadIn(s, a.target)
    row.expiresAt = thread.timer > 0 ? now + thread.timer : 0
    s.chats.messages.push(row); thread.lastAt = now; draftIn(s, a.target).text = ''
    return
  }
  if (a.kind === 'chat.schedule') {
    writable(s, a.target)
    if (!a.text.trim() && !a.extra) throw new Error('Scheduled message is empty')
    if (!Number.isSafeInteger(a.value) || a.value <= now) throw new Error('Choose a future time')
    const id = operationId(s, a, now)
    if (!unseenOperation(s, id)) return
    const row = new ScheduledChat()
    row.id = id; row.thread = a.target; row.body = a.text; row.media = a.extra; row.due = a.value
    s.chats.scheduled.push(row)
    draftIn(s, a.target).text = ''
    return
  }
  if (a.kind === 'chat.schedule.sent') {
    for (const row of s.chats.scheduled) if (row.id === a.id && row.thread === a.target && row.status === 'pending') {
      writable(s, row.thread)
      if (row.due > now) throw new Error('Scheduled message is not due')
      row.status = 'sent'
      const message = new ChatMessage()
      message.id = row.id; message.thread = row.thread; message.body = row.body; message.media = row.media
      message.author = s.owner; message.at = now
      const thread = threadIn(s, row.thread)
      message.expiresAt = thread.timer > 0 ? now + thread.timer : 0
      s.chats.messages.push(message); thread.lastAt = now
      return
    }
    return
  }
  if (a.kind === 'chat.pin' || a.kind === 'chat.archive' || a.kind === 'chat.mute' || a.kind === 'chat.read' || a.kind === 'chat.timer') {
    const row = threadIn(s, a.target)
    if (a.kind === 'chat.pin') row.pinned = a.value !== 0
    if (a.kind === 'chat.archive') row.archived = a.value !== 0
    if (a.kind === 'chat.mute') row.muted = a.value !== 0
    if (a.kind === 'chat.read') row.readThrough = now
    if (a.kind === 'chat.timer') {
      if (!Number.isSafeInteger(a.value) || a.value < 0) throw new Error('Invalid timer')
      row.timer = a.value
    }
    return
  }
  if (a.kind === 'chat.batch.delete' || a.kind === 'chat.batch.pin') {
    for (const id of a.items) threadIn(s, id)
    for (const id of a.items) {
      if (a.kind === 'chat.batch.delete') applyChat(s, new Action('chat.delete', id), now)
      else threadIn(s, id).pinned = a.value !== 0
    }
    return
  }
  if (a.kind === 'chat.batch.read' || a.kind === 'chat.batch.mute' || a.kind === 'chat.batch.archive') {
    for (const id of a.items) threadIn(s, id)
    for (const id of a.items) {
      const row = threadIn(s, id)
      if (a.kind === 'chat.batch.read') row.readThrough = now
      if (a.kind === 'chat.batch.mute') row.muted = a.value !== 0
      if (a.kind === 'chat.batch.archive') row.archived = a.value !== 0
    }
    return
  }
  if (a.kind === 'chat.delete' || a.kind === 'chat.request.delete') {
    threadIn(s, a.target)
    const threads: ChatThread[] = []
    const messages: ChatMessage[] = []
    const drafts: ChatDraft[] = []
    const scheduled: ScheduledChat[] = []
    for (const row of s.chats.threads) if (row.id !== a.target) threads.push(row)
    for (const row of s.chats.messages) if (row.thread !== a.target) messages.push(row)
    for (const row of s.chats.drafts) if (row.thread !== a.target) drafts.push(row)
    for (const row of s.chats.scheduled) if (row.thread !== a.target) scheduled.push(row)
    s.chats.threads = threads; s.chats.messages = messages; s.chats.drafts = drafts; s.chats.scheduled = scheduled
    return
  }
  if (a.kind === 'chat.request.accept') {
    const thread = threadIn(s, a.target)
    if (thread.request !== 'pending' || !readable(s, a.target)) throw new Error('Request unavailable')
    seedPeople(s, [a.target])
    thread.request = 'accepted'
    return
  }
  if (a.kind === 'chat.request.open') {
    if (s.remote || !a.target || a.target === s.owner || a.target === 'self' ||
      s.people.groups.some(g => g.id === a.target) || isBlocked(s, a.target)) throw new Error('Invalid request')
    if (!s.chats.threads.some(t => t.id === a.target)) ensureChat(s, a.target, a.target)
    threadIn(s, a.target).request = 'pending'
    return
  }
  if (a.kind === 'chat.request.block') { threadIn(s, a.target); applyPeople(s, new Action('people.block', a.target), now); return }
  if (a.kind === 'chat.receive') {
    if (s.remote) throw new Error('Controlled peer unavailable in remote mode')
    if (!readable(s, a.target)) throw new Error('Sender blocked or group unavailable')
    if (!s.settings.sealed && !s.people.contacts.some(c => c.id === a.target) &&
      !s.people.groups.some(g => g.id === a.target)) throw new Error('Unknown sealed sender rejected')
    const thread = threadIn(s, a.target)
    const id = operationId(s, a, now)
    if (!unseenOperation(s, id)) return
    const row = new ChatMessage()
    row.id = id; row.thread = a.target; row.body = a.text; row.author = a.extra || a.target; row.at = now
    row.preview = chatLinkPreview(a.text)
    row.expiresAt = thread.timer > 0 ? now + thread.timer : 0
    const media = a.items.length ? a.items[0] : ''
    row.media = s.settings.download ? media : ''
    row.pendingMedia = s.settings.download ? '' : media
    row.viewOnce = a.value === 1 && !!media
    s.chats.messages.push(row); thread.lastAt = now
    return
  }
  if (a.kind === 'chat.poll') {
    writable(s, a.target)
    if (!a.text.trim() || a.items.length < 2) throw new Error('Poll needs a question and choices')
    const id = operationId(s, a, now)
    if (!unseenOperation(s, id)) return
    const row = new ChatMessage(); row.id = id; row.thread = a.target; row.author = s.owner; row.at = now
    const poll = new ChatPoll(); poll.question = a.text; poll.options = a.items.slice(); row.poll = poll
    const timer = threadIn(s, a.target).timer
    row.expiresAt = timer > 0 ? now + timer : 0
    s.chats.messages.push(row); threadIn(s, a.target).lastAt = now; return
  }
  const message = messageIn(s, a.target, a.id)
  if (!readable(s, a.target) || message.deletedForMe || (message.deletedForAll && a.kind !== 'chat.delete.me') ||
    (message.expiresAt > 0 && message.expiresAt <= now)) throw new Error('Message no longer available')
  if (a.kind === 'chat.edit') {
    if (message.author !== s.owner || message.deletedForAll || !a.text.trim() || message.media || message.poll) throw new Error('Cannot edit message')
    message.edited.push(message.body); message.body = a.text; message.preview = chatLinkPreview(a.text); return
  }
  if (a.kind === 'chat.react') {
    if (message.deletedForAll || !a.text) throw new Error('Cannot react')
    const kept: ChatReaction[] = []
    for (const row of message.reactions) if (row.author !== s.owner) kept.push(row)
    message.reactions = kept
    const reaction = new ChatReaction(); reaction.author = s.owner; reaction.emoji = a.text
    message.reactions.push(reaction); return
  }
  if (a.kind === 'chat.unreact') {
    const kept: ChatReaction[] = []
    for (const row of message.reactions) if (row.author !== s.owner || row.emoji !== a.text) kept.push(row)
    message.reactions = kept; return
  }
  if (a.kind === 'chat.delete.me') {
    message.deletedForMe = true; message.body = ''; message.media = ''; message.pendingMedia = ''; message.preview = ''; message.edited = []
    return
  }
  if (a.kind === 'chat.delete.all') {
    if (message.author !== s.owner) throw new Error('Only your message can be recalled')
    message.deletedForAll = true; message.body = ''; message.media = ''; message.pendingMedia = ''; message.preview = ''
    message.edited = []; message.poll = null; message.reactions = []
    for (const row of s.chats.messages) if (row.thread === a.target && row.quoteId === message.id) row.quoteBody = ''
    return
  }
  if (a.kind === 'chat.download') {
    if (!message.pendingMedia || !a.extra || message.viewed || !readable(s, a.target)) throw new Error('Download unavailable')
    message.media = a.extra
    message.pendingMedia = ''
    return
  }
  if (a.kind === 'chat.view') {
    if (!message.viewOnce || message.viewed || !message.media) throw new Error('Media already viewed')
    message.viewed = true; return
  }
  if (a.kind === 'chat.message.pin') { message.pinned = a.value !== 0; return }
  if (a.kind === 'chat.message.star') { message.starred = a.value !== 0; return }
  if (a.kind === 'chat.receipt') {
    if (message.author !== s.owner || !s.settings.receipts || a.text !== 'delivered' && a.text !== 'read') return
    if (message.status !== 'read') message.status = a.text
    return
  }
  if (a.kind === 'chat.preview') {
    if (!message.deletedForAll && !message.deletedForMe && (!message.expiresAt || message.expiresAt > now) &&
      (!message.viewOnce || !message.viewed)) message.preview = a.text
    return
  }
  if (a.kind === 'chat.vote') {
    if (!message.poll) throw new Error('Poll unavailable')
    let optionExists = false
    for (const option of message.poll.options) if (option === a.text) optionExists = true
    if (!optionExists) throw new Error('Choice unavailable')
    const kept: ChatVote[] = []
    for (const vote of message.poll.votes) if (vote.author !== s.owner) kept.push(vote)
    message.poll.votes = kept
    const vote = new ChatVote(); vote.author = s.owner; vote.option = a.text; message.poll.votes.push(vote)
    return
  }
  throw new Error('Unknown chat action')
}

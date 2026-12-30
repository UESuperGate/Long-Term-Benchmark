import { Action } from './ClientAction'
import { ChatState, applyChat, tickChats } from './Chats'
import { PeopleState, applyPeople, seedPeople } from './People'
import { CallState, applyCall } from './Calls'
import { SettingsState, applySettings } from './Settings'

export class ClientState {
  version: number = 1
  owner: string = ''
  rev: number = 0
  remote: boolean = false
  chats: ChatState = new ChatState()
  people: PeopleState = new PeopleState()
  calls: CallState = new CallState()
  settings: SettingsState = new SettingsState()
  cursor: number = 0
  localSlot: number = -1
  cloudSlot: number = -1
}

export interface ClientPort {
  read(): Promise<string | null>
  write(data: string): Promise<void>
  submit(action: Action, request: number, revision: number, proxy: string): Promise<void>
  save(data: string, cloud: boolean, slot: number): Promise<void>
  restore(cloud: boolean, slot: number): Promise<string>
  allowed(action: Action): boolean
  remote: boolean
}

function unique(ids: string[]): boolean {
  return ids.every((id: string, i: number) => typeof id === 'string' && id.length > 0 && ids.indexOf(id) === i)
}

export function decodeClient(raw: string, owner: string): ClientState {
  const s = JSON.parse(raw) as ClientState
  if (!owner || s.owner !== owner || s.version !== 1 || !Number.isSafeInteger(s.rev) || s.rev < 0 ||
    !s.settings || !s.calls || !s.people || !s.chats || typeof s.settings.lock !== 'boolean' ||
    !unique(s.chats.threads.map(t => t.id)) || !unique(s.chats.messages.map(m => m.id)) ||
    !unique(s.people.contacts.map(c => c.id).concat(s.people.groups.map(g => g.id))) ||
    s.chats.messages.some(m => !s.chats.threads.some(t => t.id === m.thread))) {
    throw new Error('Invalid account snapshot')
  }
  return s
}

export function notificationFor(s: ClientState, a: Action, now: number): string {
  if (a.kind === 'people.story.peer') {
    const person = s.people.contacts.find(c => c.id === a.target)
    if (!person || person.mutedStory || person.hiddenStory || person.blocked) return ''
    return 'New story · ' + (person.nickname || person.name)
  }
  if (a.kind !== 'chat.receive') return ''
  const thread = s.chats.threads.find(t => t.id === a.target)
  const rule = s.settings.notifications.find(item => item.thread === a.target)
  if (!thread || thread.muted || (rule && rule.muteUntil > now)) return ''
  return 'New message · ' + thread.title + ' · ' + (rule ? rule.sound : 'Default')
}

// Only the authenticated gateway may supply ordered peer events. Never dispatch arbitrary server commands.
function ingest(s: ClientState, envelope: Action, now: number): void {
  if (!s.remote || envelope.value !== s.cursor + 1 || !envelope.target || envelope.items.length !== 1) {
    throw new Error('Out-of-order event')
  }
  const kind = envelope.items[0]
  const action = new Action(kind, envelope.target, envelope.id, envelope.text, envelope.extra)
  if (kind === 'chat.receive' || kind === 'chat.receipt') {
    const group = s.people.groups.find(g => g.id === action.target)
    if (group ? !group.members.includes(action.extra) : action.target !== action.extra ||
      !s.people.contacts.some(c => c.id === action.extra)) throw new Error('Wrong sender')
    if (action.extra === s.owner || !action.id) throw new Error('Invalid message origin')
    if (s.people.contacts.some(c => c.id === action.extra && c.blocked) ||
      (group && (group.blocked || !group.members.includes(s.owner)))) {
      s.cursor = envelope.value
      return
    }
  }
  // Reuse the controlled input reducers after authenticating and allowlisting the external event.
  s.remote = false
  try {
    if (kind === 'chat.receive' || kind === 'chat.receipt') applyChat(s, action, now)
    else if (kind === 'call.link.request') applyCall(s, action, now)
    else if (kind === 'people.group.request' || kind === 'people.story.peer.view') applyPeople(s, action, now)
    else if (kind === 'people.story.peer' && !action.extra) applyPeople(s, action, now)
    else throw new Error('Unsupported peer event')
    s.cursor = envelope.value
  } finally { s.remote = true }
}

function maintain(s: ClientState, now: number): void {
  tickChats(s, now)
  s.people.stories = s.people.stories.filter(item => item.expires > now)
  for (const rule of s.settings.notifications) {
    if (rule.muteUntil > 0 && rule.muteUntil <= now) {
      rule.muteUntil = 0
      const thread = s.chats.threads.find(t => t.id === rule.thread)
      if (thread) thread.muted = false
    }
  }
}

// Captured account, generation and live capability must all survive each async boundary.
export class ClientStore {
  private port: ClientPort
  private owner: string
  private current: () => string
  private epoch: number = 0
  private sequence: number = 0
  private writing: boolean = false
  private data: ClientState | null = null

  constructor(owner: string, port: ClientPort, current: () => string) {
    this.owner = owner
    this.port = port
    this.current = current
  }

  close(): void { this.epoch++; this.data = null }

  private check(token: number, action: Action): void {
    if (token !== this.epoch || !this.owner || this.current() !== this.owner || !this.port.allowed(action)) {
      throw new Error('Account or capability changed')
    }
  }

  async open(contacts: string[], now: number = Date.now()): Promise<ClientState> {
    if (this.writing) throw new Error('Update pending')
    const token = ++this.epoch
    const action = new Action('open')
    this.check(token, action)
    const raw = await this.port.read()
    this.check(token, action)
    const next = raw === null ? new ClientState() : decodeClient(raw, this.owner)
    next.owner = this.owner
    next.remote = this.port.remote
    if (raw === null) {
      seedPeople(next, contacts)
      next.people.badgeOwned = !next.remote
    } else {
      seedPeople(next, contacts.filter((id: string) => !next.people.contacts.some(c => c.id === id)))
      if (next.calls.live.phase && next.calls.live.phase !== 'ended') {
        applyCall(next, new Action('call.end', next.calls.live.id), now)
      }
    }
    maintain(next, now)
    const encoded = JSON.stringify(next)
    if (encoded !== raw) {
      this.writing = true
      try { await this.port.write(encoded) } finally { this.writing = false }
      this.check(token, action)
    }
    this.data = next
    return decodeClient(encoded, this.owner)
  }

  async run(input: Action, now: number = Date.now()): Promise<ClientState> {
    const before = this.data
    if (!before || this.writing) throw new Error('Client unavailable or busy')
    const a = new Action(input.kind, input.target, input.id, input.text, input.extra, input.value, input.items)
    const token = this.epoch
    this.check(token, a)
    const request = ++this.sequence
    this.writing = true
    try {
      const raw = JSON.stringify(before)
      const next = decodeClient(raw, this.owner)
      maintain(next, now)
      if (a.kind === 'event.apply') ingest(next, a, now)
      else if (a.kind.startsWith('chat.')) applyChat(next, a, now)
      else if (a.kind.startsWith('people.')) applyPeople(next, a, now)
      else if (a.kind.startsWith('call.')) applyCall(next, a, now)
      else if (a.kind.startsWith('settings.')) applySettings(next, a, now)
      else if (a.kind !== 'tick' && a.kind !== 'backup.save' && a.kind !== 'backup.restore') {
        throw new Error('Unsupported action')
      }
      if (a.kind === 'chat.mute' || a.kind === 'chat.batch.mute') {
        for (const rule of next.settings.notifications) {
          if (a.kind === 'chat.mute' ? a.target === rule.thread : a.items.includes(rule.thread)) rule.muteUntil = 0
        }
      }
      if (a.kind === 'chat.receipt' && next.remote) throw new Error('Controlled receipts require local mode')
      const cloud = next.settings.cloud
      const slot = cloud ? next.cloudSlot : next.localSlot
      if (a.kind === 'backup.restore') {
        if (slot < 0) throw new Error('No backup in this location')
        const restored = decodeClient(await this.port.restore(cloud, slot), this.owner)
        this.check(token, a)
        // Restore conversations, never roll back device trust, PIN, block lists or live calls.
        next.chats = restored.chats
        next.chats.messages = next.chats.messages.filter(m => !m.viewOnce)
        next.chats.scheduled = next.chats.scheduled.filter(job =>
          !before.chats.scheduled.some(prior => prior.id === job.id && prior.status === 'sent'))
        maintain(next, now)
      } else if (a.kind === 'backup.save' || (a.kind === 'tick' && next.settings.backupDue > 0 &&
        next.settings.backupDue <= now)) {
        const staged = slot === 0 ? 1 : 0
        await this.port.save(JSON.stringify(next), cloud, staged)
        this.check(token, a)
        if (cloud) next.cloudSlot = staged
        else next.localSlot = staged
        next.settings.backupAt = now
        if (next.settings.backupDue > 0) next.settings.backupDue = now + 86400000
      }
      if (JSON.stringify(next) === raw) return decodeClient(raw, this.owner)
      next.rev++
      const encoded = JSON.stringify(next)
      const result = decodeClient(encoded, this.owner)
      this.check(token, a)
      let outbound = a
      if (a.kind === 'chat.draft' && next.settings.typing && next.remote) {
        outbound = new Action('chat.typing', a.target, '', '', '', a.text ? 1 : 0)
      }
      if (!['chat.read', 'chat.batch.read'].includes(a.kind) || next.settings.receipts) {
        await this.port.submit(outbound, request, next.rev, next.settings.proxy)
      }
      this.check(token, a)
      await this.port.write(encoded)
      this.check(token, a)
      this.data = next
      return result
    } finally { this.writing = false }
  }
}

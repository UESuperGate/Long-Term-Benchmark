import type { ClientState } from './FullClient'
import { Action } from './ClientAction'
import { applyChat } from './Chats'

export class CallRecord {
  id: string = ''
  peer: string = ''
  started: number = 0
  ended: number = 0
  result: string = ''
  group: boolean = false
}

export class CallLink {
  id: string = ''
  title: string = ''
  url: string = ''
  approval: boolean = true
  revoked: boolean = false
  requests: string[] = []
  approved: string[] = []
  denied: string[] = []
}

export class LiveCall {
  id: string = ''
  peer: string = ''
  link: string = ''
  participant: string = ''
  phase: string = ''
  microphone: boolean = true
  video: boolean = false
  front: boolean = true
  speaker: boolean = false
  started: number = 0
  permission: boolean = false
}

export class CallState {
  history: CallRecord[] = []
  links: CallLink[] = []
  live: LiveCall = new LiveCall()
  filter: string = 'all'
}

function linkFor(s: ClientState, id: string): CallLink {
  const link = s.calls.links.find((item: CallLink) => item.id === id)
  if (!link) throw new Error('Call link unavailable')
  return link
}

function controlled(s: ClientState): void {
  if (s.remote) throw new Error('Controlled peer action unavailable in remote mode')
}

function validPeer(s: ClientState, id: string): boolean {
  return id === s.owner || s.people.contacts.some(person => person.id === id && !person.blocked)
}

function joinAllowed(s: ClientState, live: LiveCall): boolean {
  if (!live.link) return s.people.contacts.some(c => c.id === live.peer && !c.blocked) ||
    s.people.groups.some(g => g.id === live.peer && !g.blocked && g.members.includes(s.owner))
  const link = linkFor(s, live.link)
  return !link.revoked && validPeer(s, live.participant) && !link.denied.includes(live.participant) &&
    (!link.approval || link.approved.includes(live.participant))
}

function finish(s: ClientState, result: string, now: number): void {
  const live = s.calls.live
  if (!live.id || live.phase === 'ended') return
  if (live.phase !== 'ready' && live.phase !== 'connecting' && live.phase !== 'active') {
    throw new Error('Invalid call state')
  }
  if (!s.calls.history.some((item: CallRecord) => item.id === live.id)) {
    const record = new CallRecord()
    record.id = live.id
    record.peer = live.peer
    record.started = live.started
    record.ended = now
    record.result = result
    record.group = live.link !== '' || s.people.groups.some(g => g.id === live.peer)
    s.calls.history.push(record)
  }
  live.phase = 'ended'
  live.permission = false
}

export function applyCall(s: ClientState, a: Action, now: number): void {
  if (a.kind === 'call.filter') {
    if (a.text !== 'all' && a.text !== 'missed') throw new Error('Invalid call filter')
    s.calls.filter = a.text
    return
  }
  if (a.kind === 'call.history.delete') {
    if (!a.id || a.extra !== 'confirm') throw new Error('Confirm history deletion')
    const index = s.calls.history.findIndex((item: CallRecord) => item.id === a.id)
    if (index < 0) throw new Error('Call record unavailable')
    s.calls.history.splice(index, 1)
    return
  }
  if (a.kind === 'call.history.missed') {
    controlled(s)
    if (!a.id || !validPeer(s, a.target) || a.target === s.owner ||
      s.calls.history.some((item: CallRecord) => item.id === a.id)) throw new Error('Invalid missed call')
    const record = new CallRecord()
    record.id = a.id
    record.peer = a.target
    record.started = now
    record.ended = now
    record.result = 'missed'
    s.calls.history.push(record)
    return
  }
  if (a.kind === 'call.link.create') {
    if (!a.id || s.calls.links.some((item: CallLink) => item.id === a.id)) throw new Error('Duplicate call link')
    if (s.remote && (!a.extra.startsWith('https://') || a.extra.includes(' '))) {
      throw new Error('Call service did not provide a link')
    }
    const link = new CallLink()
    link.id = a.id
    link.title = a.text.trim() || 'Call link'
    // Local demonstration link is deliberately not advertised as a remotely usable URL.
    link.url = s.remote ? a.extra : 'Local call link ' + a.id
    link.approval = a.value !== 0
    s.calls.links.push(link)
    return
  }
  if (a.kind === 'call.link.rename') {
    const link = linkFor(s, a.target)
    if (link.revoked || !a.text.trim()) throw new Error('Invalid call link name')
    link.title = a.text.trim().slice(0, 80)
    return
  }
  if (a.kind === 'call.link.revoke') {
    const link = linkFor(s, a.target)
    if (link.revoked || a.extra !== 'confirm') throw new Error('Call link already revoked or unconfirmed')
    link.revoked = true
    link.requests = []
    link.approved = []
    return
  }
  if (a.kind === 'call.link.share') {
    const link = linkFor(s, a.id)
    if (link.revoked || !a.target || a.target === s.owner) throw new Error('Invalid share target')
    applyChat(s, new Action('chat.send', a.target, a.extra, link.url), now)
    return
  }
  if (a.kind === 'call.link.request') {
    controlled(s)
    const link = linkFor(s, a.target)
    if (link.revoked || !validPeer(s, a.id) || a.id === s.owner || link.denied.includes(a.id)) throw new Error('Join unavailable')
    if (!link.requests.includes(a.id) && !link.approved.includes(a.id)) link.requests.push(a.id)
    return
  }
  if (a.kind === 'call.link.approve' || a.kind === 'call.link.deny') {
    const link = linkFor(s, a.target)
    if (link.revoked || !link.requests.includes(a.id)) throw new Error('No pending join request')
    if (a.kind === 'call.link.approve' && !validPeer(s, a.id)) throw new Error('Peer unavailable')
    link.requests.splice(link.requests.indexOf(a.id), 1)
    if (a.kind === 'call.link.approve') {
      if (!link.approved.includes(a.id)) link.approved.push(a.id)
    } else {
      link.approved = link.approved.filter((id: string) => id !== a.id)
      if (!link.denied.includes(a.id)) link.denied.push(a.id)
    }
    return
  }
  if (a.kind === 'call.prepare' || a.kind === 'call.link.join') {
    if (!a.id || !a.target || (s.calls.live.phase && s.calls.live.phase !== 'ended')) throw new Error('Call already open')
    let linkId = ''
    if (a.kind === 'call.link.join') {
      const link = linkFor(s, a.target)
      if (s.remote && a.extra !== s.owner) throw new Error('Join identity mismatch')
      if (!validPeer(s, a.extra) || link.revoked || link.denied.includes(a.extra) ||
        (link.approval && !link.approved.includes(a.extra))) throw new Error('Join approval required')
      linkId = link.id
    } else if (!s.people.contacts.some(person => person.id === a.target && !person.blocked) &&
      !s.people.groups.some(group => group.id === a.target && !group.blocked && group.members.includes(s.owner))) {
      throw new Error('Call recipient unavailable')
    }
    const live = new LiveCall()
    live.id = a.id
    live.peer = a.target
    live.link = linkId
    live.participant = linkId ? a.extra : s.owner
    live.phase = 'ready'
    live.started = now
    s.calls.live = live
    return
  }
  const live = s.calls.live
  if (!live.id || a.target !== live.id || live.phase === 'ended') throw new Error('Call no longer available')
  if (a.kind === 'call.microphone' || a.kind === 'call.video' || a.kind === 'call.camera' || a.kind === 'call.speaker') {
    if (live.phase !== 'ready' && live.phase !== 'active') throw new Error('Call controls unavailable')
    if (a.kind === 'call.microphone') live.microphone = !live.microphone
    if (a.kind === 'call.video') live.video = !live.video
    if (a.kind === 'call.camera') live.front = !live.front
    if (a.kind === 'call.speaker') live.speaker = !live.speaker
    return
  }
  if (a.kind === 'call.connect') {
    if (live.phase !== 'ready') throw new Error('Call already started')
    if (!joinAllowed(s, live)) throw new Error('Call link permission changed')
    if (a.value !== 1) throw new Error('Call permission unavailable')
    live.permission = true
    live.phase = 'connecting'
    return
  }
  if (a.kind === 'call.connected') {
    if (live.phase !== 'connecting' || !live.permission) throw new Error('Stale call signal')
    if (!joinAllowed(s, live)) throw new Error('Call link permission changed')
    live.phase = 'active'
    return
  }
  if (a.kind === 'call.end') {
    finish(s, live.phase === 'active' ? 'completed' : 'cancelled', now)
    return
  }
  if (a.kind === 'call.missed') {
    finish(s, 'missed', now)
    return
  }
  throw new Error('Unsupported call action')
}

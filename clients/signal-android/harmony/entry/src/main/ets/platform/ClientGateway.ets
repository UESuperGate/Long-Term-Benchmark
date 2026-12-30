import fs from '@ohos.file.fs'
import fileUri from '@ohos.file.fileuri'
import { ChatFiles } from './ChatFiles'
import http from '@ohos.net.http'
import connection from '@ohos.net.connection'
import util from '@ohos.util'
import crypto from '@ohos.security.cryptoFramework'
import { ClientPort } from '../core/FullClient'
import { Action } from '../core/ClientAction'
import { PrivateRecord } from './PrivateRecord'
import { ClientArchive } from './ClientArchive'

// Configure a trusted workspace service in the integration build. Empty uses only private local files.
export const CLIENT_ORIGIN: string = ''

interface WireRequest {
  owner: string
  request: number
  revision: number
  action: Action
}

interface WireResponse {
  owner: string
  request: number
  revision: number
  accepted: boolean
  title?: string
  url?: string
  objectId?: string
  archive?: string
  link?: string
  phase?: string
  event?: Action
}

async function digest(value: string): Promise<string> {
  const md = crypto.createMd('SHA256')
  await md.update({ data: new util.TextEncoder().encodeInto(value) })
  let id = ''
  for (const byte of (await md.digest()).data) id += byte.toString(16).padStart(2, '0')
  return id
}

export class ClientGateway implements ClientPort {
  remote: boolean
  private directory: string
  private owner: string
  private scope: string
  private origin: string
  files: ChatFiles
  private file: PrivateRecord
  private archive: ClientArchive
  private active: () => boolean
  private proxy: string = ''
  private serial: number = 0

  private constructor(directory: string, owner: string, scope: string, origin: string, active: () => boolean) {
    this.directory = directory
    this.owner = owner
    this.scope = scope
    this.origin = origin
    this.remote = origin.length > 0
    this.active = active
    this.files = new ChatFiles(directory, scope)
    this.file = new PrivateRecord(directory, 'client-' + scope)
    this.archive = new ClientArchive(directory, scope)
  }

  static async create(directory: string, owner: string, active: () => boolean,
    origin: string = CLIENT_ORIGIN): Promise<ClientGateway> {
    if (!owner || (origin && !/^https:\/\/[a-z0-9.-]+(:[0-9]{1,5})?$/i.test(origin))) throw new Error('Invalid client configuration')
    const scope = (await digest(JSON.stringify([owner, origin]))).slice(0, 40)
    return new ClientGateway(directory, owner, scope, origin, active)
  }

  allowed(a: Action): boolean {
    return this.active() && (!this.remote || !/\.(simulate|fixture|mock|peer|inject|demo)/i.test(a.kind))
  }

  async read(): Promise<string | null> { return await this.file.read() }

  async write(data: string): Promise<void> {
    if (!this.active()) throw new Error('Workspace closed')
    await this.file.write(data)
  }

  setProxy(proxy: string): void { this.proxy = proxy }

  private async exchange(a: Action, id: number, revision: number, proxy: string): Promise<WireResponse> {
    const wire: WireRequest = { owner: this.owner, request: id, revision: revision, action: a }
    const payload = JSON.stringify(wire)
    const key = await digest(JSON.stringify([this.scope, revision, a]))
    const headers: Record<string, string> = { 'Content-Type': 'application/json', 'Idempotency-Key': key }
    const options: http.HttpRequestOptions = {
      method: http.RequestMethod.POST, header: headers, extraData: payload,
      usingCache: false, connectTimeout: 8000, readTimeout: 15000, expectDataType: http.HttpDataType.STRING
    }
    if (proxy) {
      const parts = proxy.split(':')
      const server: connection.HttpProxy = { host: parts[0], port: Number(parts[1]), exclusionList: [] }
      options.usingProxy = server
    }
    if (!this.allowed(a)) throw new Error('Service unavailable')
    const client = http.createHttp()
    try {
      const response = await client.request(this.origin + '/v1/workspace/' + a.kind.split('.')[0], options)
      if (response.responseCode !== 200 || typeof response.result !== 'string') throw new Error('Service rejected the change')
      const ack = JSON.parse(response.result) as WireResponse
      if (!this.active() || ack.accepted !== true || ack.owner !== this.owner || ack.request !== id ||
        ack.revision !== revision) throw new Error('Unmatched service acknowledgement')
      return ack
    } finally { client.destroy() }
  }

  async preview(url: string, revision: number): Promise<string> {
    if (!/^https?:\/\/[a-z0-9.-]+(?:[/?#]|$)/i.test(url)) return ''
    if (!this.remote) {
      // Reproducible metadata from the controlled provider. Other sites keep the local host/path summary.
      if (url === 'https://signal.org/' || url === 'https://signal.org') return 'Signal · Private Messenger'
      if (url === 'https://example.com/' || url === 'https://example.com') return 'Example Domain'
      return ''
    }
    const ack = await this.exchange(new Action('preview.lookup', '', '', url), ++this.serial, revision, this.proxy)
    return ack.url === url && typeof ack.title === 'string' ? ack.title.trim().slice(0, 160) : ''
  }

  async poll(cursor: number, revision: number): Promise<Action | null> {
    const ack = await this.exchange(new Action('events.next', '', '', '', '', cursor),
      ++this.serial, revision, this.proxy)
    if (!ack.event) return null
    const e = ack.event
    if (!Number.isSafeInteger(e.value) || e.value !== cursor + 1 || typeof e.target !== 'string' ||
      typeof e.id !== 'string' || typeof e.text !== 'string' || typeof e.extra !== 'string' ||
      !['chat.receipt', 'chat.receive', 'call.link.request', 'people.group.request', 'people.story.peer',
        'people.story.peer.view'].includes(e.kind)) throw new Error('Invalid server event')
    return new Action('event.apply', e.target, e.id, e.text, e.extra, e.value, [e.kind])
  }

  async prepareLink(a: Action, revision: number): Promise<Action> {
    const request = new Action('call.link.reserve', '', a.id, a.text, '', a.value)
    const ack = await this.exchange(request, ++this.serial, revision, this.proxy)
    if (!ack.link || !/^https:\/\/[^\s@]+\/.+/.test(ack.link)) throw new Error('Call link unavailable')
    return new Action(a.kind, a.target, a.id, a.text, ack.link, a.value)
  }

  private async upload(a: Action, revision: number, proxy: string): Promise<Action> {
    // Upload only explicitly selected app-owned media. Never send a device path.
    const path = new fileUri.FileUri(a.extra).path
    if (!path.startsWith(this.directory + '/') || path.includes('/../') ||
      !/\.(jpg|jpeg|png|gif|webp|mp4)$/i.test(path)) throw new Error('Unsupported attachment')
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY)
    try {
      const size = fs.statSync(file.fd).size
      if (size <= 0 || size > 33554432) throw new Error('Unsupported attachment size')
      const upload = await digest(JSON.stringify([this.scope, revision, a.kind, a.id, path]))
      let offset = 0
      let objectId = ''
      while (offset < size) {
        const chunk = new Uint8Array(Math.min(196608, size - offset))
        if (fs.readSync(file.fd, chunk.buffer) !== chunk.length) throw new Error('Incomplete media read')
        const part = new Action('media.chunk', upload, offset.toString(), new util.Base64Helper().encodeToStringSync(chunk), '', size)
        const reply = await this.exchange(part, ++this.serial, revision, proxy)
        offset += chunk.length
        objectId = reply.objectId ?? ''
      }
      if (!/^[a-zA-Z0-9_-]{1,256}$/.test(objectId)) throw new Error('Missing uploaded object')
      return new Action(a.kind, a.target, a.id, a.text, 'object:' + objectId, a.value, a.items)
    } finally { fs.closeSync(file.fd) }
  }

  async submit(a: Action, request: number, revision: number, proxy: string): Promise<void> {
    if (!this.remote || a.kind.startsWith('backup.') || a.kind === 'tick' || a.kind === 'event.apply' || a.kind === 'call.connected') return
    // Local preferences, contacts and private drafts never leave this installation.
    if ((a.kind.startsWith('chat.') && a.target === 'self') || /^settings\.(?!device|link|unlink|rename|debug|help|wallet|payment|number|sealed|typing|receipts)/i.test(a.kind) ||
      /^people\.(contact\.(edit|compare|verify)|note|nick|save|appearance|wallpaper|verify|scan|safety)/i.test(a.kind) ||
      /^chat\.(download|delete\.me|delete$|draft|schedule$|select|archive|star|mute|pinThread|mark|open|message\.star|batch\.mute|batch\.archive|batch\.delete|batch\.pin)/i.test(a.kind)) return
    let command = a
    if (a.extra.startsWith('file:') && ['people.story.publish', 'people.profile.avatar', 'chat.send', 'chat.forward',
      'chat.schedule.sent'].includes(a.kind)) command = await this.upload(a, revision, proxy)
    if ([command.text, command.extra].some((v: string) => /^(file:|datashare:|\/data\/)/.test(v))) {
      throw new Error('Upload the attachment before remote delivery')
    }
    const response = await this.exchange(command, request, revision, proxy)
    if (a.kind === 'call.connect' && response.phase !== 'active') throw new Error('Call was not connected')
  }

  async save(data: string, cloud: boolean, slot: number): Promise<void> {
    const name = (cloud ? 'cloud-' : 'local-') + slot.toString()
    const encrypted = await this.archive.seal(data, name)
    if (!this.active()) throw new Error('Account changed')
    if (cloud && this.remote) {
      await this.exchange(new Action('backup.upload', name, '', encrypted), ++this.serial, 0, this.proxy)
    } else {
      await new PrivateRecord(this.directory, name + '-' + this.scope).write(encrypted)
    }
  }

  async restore(cloud: boolean, slot: number): Promise<string> {
    const name = (cloud ? 'cloud-' : 'local-') + slot.toString()
    const data = cloud && this.remote ?
      (await this.exchange(new Action('backup.download', name), ++this.serial, 0, this.proxy)).archive :
      await new PrivateRecord(this.directory, name + '-' + this.scope).read()
    if (!this.active() || !data) throw new Error('Archive unavailable')
    return await this.archive.unseal(data, name)
  }
}

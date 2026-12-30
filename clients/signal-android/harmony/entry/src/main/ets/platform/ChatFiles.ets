import fs from '@ohos.file.fs'
import fileUri from '@ohos.file.fileuri'
import util from '@ohos.util'
import { ClientState } from '../core/FullClient'
import { Action } from '../core/ClientAction'

// Keep chat-owned copies apart from the editor, catalog and the user's original files.
export class ChatFiles {
  private root: string
  private staged: string = ''
  constructor(directory: string, scope: string) {
    this.root = directory + '/messages-' + scope
    if (!fs.accessSync(this.root)) fs.mkdirSync(this.root)
  }

  async prepare(a: Action, s: ClientState): Promise<Action> {
    let source = ''
    if (a.kind === 'chat.send') source = a.extra
    if (a.kind === 'chat.receive' && s.settings.download && a.items.length) source = a.items[0]
    if (a.kind === 'chat.download') {
      const row = s.chats.messages.find(m => m.thread === a.target && m.id === a.id)
      if (!row || !row.pendingMedia || row.viewed || row.deletedForAll || row.deletedForMe) throw new Error('Media unavailable')
      source = row.pendingMedia
    }
    if (!source) return a
    const file = fs.openSync(source, fs.OpenMode.READ_ONLY)
    try {
      const length = fs.statSync(file.fd).size
      if (length <= 0 || length > 33554432) throw new Error('Media must be at most 32 MB')
      const name = new fileUri.FileUri(source).name
      const ext = name.substring(name.lastIndexOf('.')).toLowerCase()
      const path = this.root + '/' + util.generateRandomUUID() + (/^\.[a-z0-9]{1,5}$/.test(ext) ? ext : '.bin')
      this.staged = path
      await fs.copyFile(file.fd, path)
      if (fs.statSync(path).size !== length) throw new Error('Incomplete media copy')
      const uri = fileUri.getUriFromPath(path)
      if (a.kind === 'chat.receive') return new Action(a.kind, a.target, a.id, a.text, a.extra, a.value, [uri])
      return new Action(a.kind, a.target, a.id, a.text, uri, a.value, a.items)
    } finally { fs.closeSync(file.fd) }
  }

  rollback(): void {
    const path = this.staged
    this.staged = ''
    if (path && fs.accessSync(path)) fs.unlinkSync(path)
  }

  collect(s: ClientState): void {
    this.staged = ''
    const retained = s.chats.messages.map(m => m.media).concat(s.chats.scheduled.map(m => m.media))
    for (const file of fs.listFileSync(this.root)) {
      if (!/^[0-9a-f-]{36}\.[a-z0-9]{1,5}$/i.test(file)) continue
      const path = this.root + '/' + file
      if (!retained.includes(fileUri.getUriFromPath(path))) fs.unlinkSync(path)
    }
  }
}

export function chatStorage(s: ClientState, thread: string): string {
  let total = 0
  const seen: string[] = []
  for (const m of s.chats.messages) {
    if (m.thread !== thread || !m.media || seen.includes(m.media)) continue
    seen.push(m.media)
    try { total += fs.statSync(new fileUri.FileUri(m.media).path).size } catch { continue }
  }
  return seen.length.toString() + ' media · ' + total.toString() + ' bytes'
}

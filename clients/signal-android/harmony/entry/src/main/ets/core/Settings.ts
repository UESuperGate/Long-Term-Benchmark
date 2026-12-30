import type { ClientState } from './FullClient'
import { Action } from './ClientAction'
import { clearMedia } from './Chats'

export class LinkedDevice {
  id: string = ''
  name: string = ''
  linkedAt: number = 0
}

export class WalletEntry {
  id: string = ''
  amount: number = 0
  label: string = ''
  at: number = 0
}

export class NotificationRule {
  thread: string = ''
  sound: string = 'Default'
  muteUntil: number = 0
}

export class SettingsState {
  lock: boolean = false
  screen: boolean = false
  receipts: boolean = true
  typing: boolean = true
  download: boolean = true
  sealed: boolean = true
  numberVisible: boolean = false
  proxy: string = ''
  backupDue: number = 0
  backupAt: number = 0
  cloud: boolean = false
  devices: LinkedDevice[] = []
  pinEnabled: boolean = false
  wallet: boolean = false
  ledger: WalletEntry[] = []
  notifications: NotificationRule[] = []
  helpSubmittedAt: number = 0
}

function controlled(s: ClientState): void {
  if (s.remote) throw new Error('Controlled device or peer action unavailable in remote mode')
}

function hostname(value: string): boolean {
  if (!value || value.length > 253 || value.startsWith('.') || value.endsWith('.') || value.includes('..')) return false
  const allowed = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-.'
  for (let i = 0; i < value.length; i++) if (!allowed.includes(value.charAt(i))) return false
  const labels = value.split('.')
  for (const label of labels) if (!label || label.length > 63 || label.startsWith('-') || label.endsWith('-')) return false
  return true
}

export function validProxy(value: string): boolean {
  if (!value || value !== value.trim() || value.includes('/') || value.includes('@') || value.includes(' ')) return false
  const parts = value.split(':')
  if (parts.length !== 2 || !hostname(parts[0])) return false
  const portText = parts[1]
  if (!portText || portText.length > 5 || portText.startsWith('0')) return false
  for (let i = 0; i < portText.length; i++) if (!'0123456789'.includes(portText.charAt(i))) return false
  const port = Number(portText)
  return Number.isSafeInteger(port) && port >= 1 && port <= 65535
}

function deviceFor(s: ClientState, id: string): LinkedDevice {
  const item = s.settings.devices.find((device: LinkedDevice) => device.id === id)
  if (!item) throw new Error('Linked device unavailable')
  return item
}

export function applySettings(s: ClientState, a: Action, now: number): void {
  if (a.kind === 'settings.lock') { s.settings.lock = a.value === 1; return }
  if (a.kind === 'settings.screen') { s.settings.screen = a.value === 1; return }
  if (a.kind === 'settings.receipts') { s.settings.receipts = a.value === 1; return }
  if (a.kind === 'settings.typing') { s.settings.typing = a.value === 1; return }
  if (a.kind === 'settings.download') { s.settings.download = a.value === 1; return }
  if (a.kind === 'settings.sealed') { s.settings.sealed = a.value === 1; return }
  if (a.kind === 'settings.number') { s.settings.numberVisible = a.value === 1; return }
  if (a.kind === 'settings.proxy') {
    if (!validProxy(a.text)) throw new Error('Enter a valid proxy host:port')
    s.settings.proxy = a.text
    return
  }
  if (a.kind === 'settings.proxy.disable') { s.settings.proxy = ''; return }
  if (a.kind === 'settings.backup.cloud') {
    s.settings.cloud = a.value === 1
    return
  }
  if (a.kind === 'settings.schedule') {
    if (a.value !== 0 && (a.value <= now || !Number.isSafeInteger(a.value))) throw new Error('Choose a future backup time')
    s.settings.backupDue = a.value
    return
  }
  if (a.kind === 'settings.media.clear') {
    if (!a.target || a.extra !== 'confirm') throw new Error('Confirm media cleanup')
    clearMedia(s, a.target)
    return
  }
  if (a.kind === 'settings.device.link') {
    if (!a.id || !a.text.trim() || !a.extra || a.extra.length < 16 ||
      s.settings.devices.some((item: LinkedDevice) => item.id === a.id)) {
      throw new Error('Invalid or repeated device link')
    }
    const device = new LinkedDevice()
    device.id = a.id
    device.name = a.text.trim().slice(0, 60)
    device.linkedAt = now
    s.settings.devices.push(device)
    return
  }
  if (a.kind === 'settings.device.rename') {
    if (!a.text.trim()) throw new Error('Enter a device name')
    deviceFor(s, a.id).name = a.text.trim().slice(0, 60)
    return
  }
  if (a.kind === 'settings.device.unlink') {
    if (a.extra !== 'confirm') throw new Error('Confirm unlink')
    deviceFor(s, a.id)
    s.settings.devices = s.settings.devices.filter((item: LinkedDevice) => item.id !== a.id)
    return
  }
  if (a.kind === 'settings.pin.changed') {
    // The gateway must complete the authority challenge first. Never place PINs or verifiers in a snapshot.
    if (a.text || a.extra || a.value !== 1) throw new Error('PIN authority confirmation required')
    s.settings.pinEnabled = true
    return
  }
  if (a.kind === 'settings.pin.change') throw new Error('PIN change requires account authority')
  if (a.kind === 'settings.notification.sound' || a.kind === 'settings.notification.mute') {
    if (!s.chats.threads.some(thread => thread.id === a.target)) throw new Error('Conversation unavailable')
    let rule = s.settings.notifications.find((item: NotificationRule) => item.thread === a.target)
    if (!rule) {
      rule = new NotificationRule()
      rule.thread = a.target
      s.settings.notifications.push(rule)
    }
    if (a.kind === 'settings.notification.sound') {
      if (!a.text.trim() || a.text.length > 60) throw new Error('Choose a sound')
      rule.sound = a.text.trim()
    } else {
      if (!Number.isSafeInteger(a.value) || a.value < 0) throw new Error('Invalid mute period')
      rule.muteUntil = a.value
      const thread = s.chats.threads.find(item => item.id === a.target)
      if (thread) thread.muted = a.value > now
    }
    return
  }
  if (a.kind === 'settings.wallet') {
    controlled(s)
    s.settings.wallet = a.value === 1
    return
  }
  if (a.kind === 'settings.wallet.entry') {
    controlled(s)
    if (!s.settings.wallet || !a.id || !Number.isSafeInteger(a.value) || !a.value ||
      s.settings.ledger.some((item: WalletEntry) => item.id === a.id)) throw new Error('Invalid ledger entry')
    const item = new WalletEntry()
    item.id = a.id
    item.amount = a.value
    item.label = a.text.slice(0, 80)
    item.at = now
    s.settings.ledger.push(item)
    return
  }
  if (a.kind === 'settings.help.submitted') {
    if (a.value !== 1 || a.text !== 'App diagnostics: account active; content excluded; credentials excluded.') {
      throw new Error('Redacted help report required')
    }
    s.settings.helpSubmittedAt = now
    return
  }
  throw new Error('Unsupported settings action')
}

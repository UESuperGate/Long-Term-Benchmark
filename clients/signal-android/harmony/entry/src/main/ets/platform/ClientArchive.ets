import crypto from '@ohos.security.cryptoFramework'
import util from '@ohos.util'
import zlib from '@ohos.zlib'
import { PrivateRecord } from './PrivateRecord'
import { BackupGzip } from './BackupGzip'
import { withMessageBackupKeys, MessageBackupKeyMaterial } from './MessageBackupCrypto'

const LIMIT = 1048576

async function compress(text: string): Promise<Uint8Array> {
  const bytes = new util.TextEncoder().encodeInto(text)
  const buffer = new Uint8Array(LIMIT)
  let length = 0
  const zip = await BackupGzip.create(async (chunk: Uint8Array) => {
    if (length + chunk.length > LIMIT) throw new Error('Backup is too large')
    buffer.set(chunk, length)
    length += chunk.length
  })
  try {
    await zip.write(bytes)
    await zip.finish()
    return buffer.slice(0, length)
  } catch (error) {
    await zip.abort()
    throw error as Error
  } finally { bytes.fill(0); buffer.fill(0) }
}

async function expand(bytes: Uint8Array): Promise<string> {
  const zip = await zlib.createZip()
  const stream: zlib.ZStream = {}
  const result = new Uint8Array(LIMIT + 1)
  if (await zip.inflateInit2(stream, 31) !== 0) throw new Error('Cannot open compressed backup')
  try {
    stream.nextIn = bytes.buffer as ArrayBuffer
    stream.availableIn = bytes.length
    stream.nextOut = result.buffer as ArrayBuffer
    stream.availableOut = result.length
    const status = await zip.inflate(stream, zlib.CompressFlushMode.FINISH)
    const state = await zip.getZStream()
    const length = result.length - (state.availableOut ?? result.length)
    if (status !== 1 || state.availableIn !== 0 || length <= 0 || length > LIMIT) throw new Error('Invalid compressed backup')
    return new util.TextDecoder('utf-8', { fatal: true }).decodeToString(result.slice(0, length))
  } finally { result.fill(0); bytes.fill(0); await zip.inflateEnd(stream) }
}

// Device-bound workspace format. Native Signal derivation is opt-in and never silently downgraded.
export class ClientArchive {
  private secret: PrivateRecord
  private scope: string
  private aci: Uint8Array | null
  constructor(directory: string, scope: string, nativeAci: Uint8Array | null = null) {
    this.secret = new PrivateRecord(directory, 'key-' + scope)
    this.scope = scope
    this.aci = nativeAci
  }

  private async key(create: boolean): Promise<crypto.SymKey> {
    const codec = new util.Base64Helper()
    const existing = await this.secret.read()
    if (!existing && !create) throw new Error('Backup key missing')
    const raw = existing ? codec.decodeSync(existing) : (await crypto.createRandom().generateRandom(32)).data
    const generator = crypto.createSymKeyGenerator('AES256')
    try {
      if (!existing) await this.secret.write(codec.encodeToStringSync(raw))
      if (this.aci) {
        return await withMessageBackupKeys(raw, this.aci, null, async (keys: MessageBackupKeyMaterial) => {
          return await generator.convertKey({ data: keys.aesKey })
        })
      }
      return await generator.convertKey({ data: raw })
    } finally { raw.fill(0) }
  }

  private params(iv: Uint8Array, tag: Uint8Array, name: string): crypto.GcmParamsSpec {
    const aad = new util.TextEncoder().encodeInto('client-v1-' + this.scope + '-' + name)
    return { algName: 'GcmParamsSpec', iv: { data: iv }, aad: { data: aad }, authTag: { data: tag } }
  }

  async seal(text: string, name: string): Promise<string> {
    const iv = (await crypto.createRandom().generateRandom(12)).data
    const cipher = crypto.createCipher('AES256|GCM')
    const compressed = await compress(text)
    const key = await this.key(true)
    try {
      await cipher.init(crypto.CryptoMode.ENCRYPT_MODE, key, this.params(iv, new Uint8Array(16), name))
      const data = (await cipher.doFinal({ data: compressed })).data
      const joined = new Uint8Array(12 + data.length)
      joined.set(iv)
      joined.set(data, 12)
      return new util.Base64Helper().encodeToStringSync(joined)
    } finally { key.clearMem(); compressed.fill(0) }
  }

  async unseal(text: string, name: string): Promise<string> {
    if (text.length > LIMIT * 2) throw new Error('Invalid archive length')
    const bytes = new util.Base64Helper().decodeSync(text)
    if (bytes.length <= 28) throw new Error('Incomplete archive')
    const key = await this.key(false)
    try {
      const cipher = crypto.createCipher('AES256|GCM')
      await cipher.init(crypto.CryptoMode.DECRYPT_MODE, key, this.params(bytes.slice(0, 12), bytes.slice(-16), name))
      return await expand((await cipher.doFinal({ data: bytes.slice(12, -16) })).data)
    } finally { key.clearMem() }
  }
}

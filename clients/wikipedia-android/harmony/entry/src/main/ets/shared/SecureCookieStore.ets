import { huks } from '@kit.UniversalKeystoreKit'
import { cryptoFramework } from '@kit.CryptoArchitectureKit'
import { preferences } from '@kit.ArkData'
import { common, bundleManager } from '@kit.AbilityKit'

// Preferences has no encryption. The AES key stays in HUKS; only GCM ciphertext is persisted.
export class SecureCookieStore {
  private static readonly alias: string = 'wikipedia_session_cookies_v1'
  private static store?: preferences.Preferences
  private static legacy?: preferences.Preferences
  private static jar: Record<string, string[]> = {}
  private static opening?: Promise<void>

  static open(context: common.UIAbilityContext): Promise<void> {
    if (!SecureCookieStore.opening) {
      const bundleName = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).name
      SecureCookieStore.store = preferences.getPreferencesSync(context, { name: `${bundleName}_preferences` })
      SecureCookieStore.legacy = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
      SecureCookieStore.opening = SecureCookieStore.load()
    }
    return SecureCookieStore.opening
  }

  static ready(): Promise<void> { return SecureCookieStore.opening ?? Promise.resolve() }

  private static encode(value: string): Uint8Array {
    const escaped = encodeURIComponent(value)
    const bytes: number[] = []
    for (let i = 0; i < escaped.length; i++) {
      if (escaped[i] === '%') { bytes.push(parseInt(escaped.substring(i + 1, i + 3), 16)); i += 2 }
      else bytes.push(escaped.charCodeAt(i))
    }
    return new Uint8Array(bytes)
  }

  private static decode(value: Uint8Array): string {
    let escaped = ''
    for (const byte of value) escaped += `%${byte.toString(16).padStart(2, '0')}`
    return decodeURIComponent(escaped)
  }

  private static async key(): Promise<void> {
    const empty: huks.HuksOptions = { properties: [] }
    if (await huks.hasKeyItem(SecureCookieStore.alias, empty)) return
    await huks.generateKeyItem(SecureCookieStore.alias, { properties: [
      { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
      { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_AES_KEY_SIZE_128 },
      { tag: huks.HuksTag.HUKS_TAG_PURPOSE,
        value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT | huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT }
    ] })
  }

  private static options(encrypt: boolean, nonce: Uint8Array, input: Uint8Array): huks.HuksOptions {
    const params: huks.HuksParam[] = [
      { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
      { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_AES_KEY_SIZE_128 },
      { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: encrypt ? huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT :
        huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
      { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
      { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
      { tag: huks.HuksTag.HUKS_TAG_NONCE, value: nonce }
    ]
    if (!encrypt) params.push({ tag: huks.HuksTag.HUKS_TAG_AE_TAG, value: input.slice(input.length - 16) })
    return { properties: params, inData: encrypt ? input : input.slice(0, input.length - 16) }
  }

  private static async cipher(encrypt: boolean, nonce: Uint8Array, input: Uint8Array): Promise<Uint8Array> {
    const options = SecureCookieStore.options(encrypt, nonce, input)
    const session = await huks.initSession(SecureCookieStore.alias, options)
    try { return (await huks.finishSession(session.handle, options)).outData as Uint8Array }
    catch (error) {
      await huks.abortSession(session.handle, options)
      throw new Error(String(error))
    }
  }

  private static async load(): Promise<void> {
    const encrypted = SecureCookieStore.store?.getSync('cookie_map_encrypted', new Uint8Array()) as Uint8Array
    if (encrypted && encrypted.length > 28) {
      try {
        await SecureCookieStore.key()
        const plain = await SecureCookieStore.cipher(false, encrypted.slice(0, 12), encrypted.slice(12))
        SecureCookieStore.jar = JSON.parse(SecureCookieStore.decode(plain)) as Record<string, string[]>
      } catch (_) {
        SecureCookieStore.jar = {}
        SecureCookieStore.store?.deleteSync('cookie_map_encrypted')
        SecureCookieStore.store?.flushSync()
      }
      return
    }
    const raw = SecureCookieStore.store?.getSync('cookie_map', '') as string ||
      SecureCookieStore.legacy?.getSync('cookie_map', '') as string || ''
    if (!raw) return
    try {
      SecureCookieStore.jar = JSON.parse(raw) as Record<string, string[]>
      await SecureCookieStore.persist()
    } finally {
      // Never retain legacy plaintext after the migration attempt.
      SecureCookieStore.store?.deleteSync('cookie_map')
      SecureCookieStore.store?.flushSync()
      SecureCookieStore.legacy?.deleteSync('cookie_map')
      SecureCookieStore.legacy?.flushSync()
    }
  }

  private static async persist(): Promise<void> {
    await SecureCookieStore.key()
    const nonce = cryptoFramework.createRandom().generateRandomSync(12).data
    const encrypted = await SecureCookieStore.cipher(true, nonce, SecureCookieStore.encode(JSON.stringify(SecureCookieStore.jar)))
    const value = new Uint8Array(nonce.length + encrypted.length)
    value.set(nonce)
    value.set(encrypted, nonce.length)
    SecureCookieStore.store?.putSync('cookie_map_encrypted', value)
    SecureCookieStore.store?.flushSync()
    SecureCookieStore.store?.deleteSync('cookie_map')
    SecureCookieStore.store?.flushSync()
    SecureCookieStore.legacy?.deleteSync('cookie_map')
    SecureCookieStore.legacy?.flushSync()
  }

  static cookieHeader(host: string): string {
    const values: string[] = []
    Object.keys(SecureCookieStore.jar).forEach((domain: string) => {
      const normalized = domain.replace(/^\./, '')
      const direct = host === normalized || host.endsWith(`.${normalized}`)
      const central = /(^|\.)(wikipedia|wikimedia|wikidata)\.org$/.test(host) &&
        /(^|\.)(wikipedia|wikimedia|wikidata)\.org$/.test(normalized)
      if (!direct && !central) return
      (SecureCookieStore.jar[domain] ?? []).forEach((entry: string) => {
        const pair = entry.split(';')[0].trim()
        const expiry = entry.match(/(?:^|;)\s*expires=([^;]+)/i)?.[1]
        if (pair && !pair.endsWith('=deleted') && (!expiry || Date.parse(expiry) > Date.now()) &&
          (direct || pair.startsWith('centralauth_'))) values.push(pair)
      })
    })
    return values.join('; ')
  }

  static userName(): string {
    for (const domain of Object.keys(SecureCookieStore.jar)) {
      for (const entry of SecureCookieStore.jar[domain] ?? []) {
        const pair = entry.split(';')[0]
        if (pair.startsWith('centralauth_User=')) return decodeURIComponent(pair.substring(17)).trim()
      }
    }
    return Object.keys(SecureCookieStore.jar).length ? SecureCookieStore.store?.getSync('account_name', '') as string ?? '' : ''
  }

  static async update(host: string, setCookie: string): Promise<void> {
    await SecureCookieStore.ready()
    const received = setCookie.split(/,(?=\s*[^;,=]+\s*=)/).map((item: string) => item.trim())
    const keys = received.map((item: string) => item.split(';')[0].split('=')[0])
    SecureCookieStore.jar[host] = (SecureCookieStore.jar[host] ?? [])
      .filter((item: string) => !keys.includes(item.split(';')[0].split('=')[0])).concat(received)
    await SecureCookieStore.persist()
  }

  static async clear(): Promise<void> {
    await SecureCookieStore.ready()
    SecureCookieStore.jar = {}
    SecureCookieStore.store?.deleteSync('cookie_map_encrypted')
    SecureCookieStore.store?.deleteSync('cookie_map')
    SecureCookieStore.store?.deleteSync('account_name')
    SecureCookieStore.store?.flushSync()
    SecureCookieStore.legacy?.deleteSync('cookie_map')
    SecureCookieStore.legacy?.flushSync()
  }
}

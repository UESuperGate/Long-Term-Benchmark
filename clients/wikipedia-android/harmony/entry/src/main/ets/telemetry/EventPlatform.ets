import { http } from '@kit.NetworkKit'
import { preferences } from '@kit.ArkData'
import { common, bundleManager } from '@kit.AbilityKit'
import { CommunityPreferences } from '../shared/CommunityPreferences'
import { SecureCookieStore } from '../shared/SecureCookieStore'
import { mainShell } from '../launch/MainShell'
import { MediaWikiService } from '../shared/MediaWikiService'
import { WikiSite } from '../shared/WikiSite'

interface EventMeta { stream: string }
interface BreadcrumbEvent {
  $schema: string
  meta: EventMeta
  dt: string
  screen_name: string
  action: string
  app_primary_language_code: string
  app_session_id: string
  app_install_id: string
  is_anon: boolean
  is_temp: boolean
}
interface TestKitchenEvent {
  $schema: string
  meta: EventMeta
  dt: string
  instrument_name: string
  action: string
  action_source: string
  element_id?: string
  action_subtype?: string
  funnel_name?: string
  funnel_entry_token?: string
  funnel_event_sequence_position?: number
  agent: TestKitchenAgent
  performer: TestKitchenPerformer
  mediawiki: TestKitchenMediawiki
}
interface TestKitchenAgent {
  app_flavor: string
  app_install_id: string
  app_version: number
  app_version_name: string
  client_platform: string
  client_platform_family: string
  device_language: string
  release_status: string
}
interface TestKitchenPerformer {
  is_logged_in: boolean
  is_temp: boolean
  session_id: string
  language_primary: string
  language_groups: string
}
interface TestKitchenMediawiki { database: string }
interface QueuedEvent { destination: string; body: string }
interface StreamSample { rate?: number; unit?: string }
interface StreamConfig { schema_title?: string; destination_event_service?: string; sample?: StreamSample }
interface StreamConfigs { streams?: Record<string, StreamConfig> }

export class EventPlatform {
  private static context?: common.UIAbilityContext
  private static prefs?: preferences.Preferences
  private static queue: QueuedEvent[] = []
  private static sessionId: string = ''
  private static flushing: boolean = false
  private static timer: number = -1
  private static testKitchenDestination: string = ''
  private static testKitchenSample: number = 1
  private static funnelToken: string = ''
  private static funnelSequence: number = 0

  static open(context: common.UIAbilityContext): void {
    if (EventPlatform.prefs) return
    EventPlatform.context = context
    EventPlatform.prefs = preferences.getPreferencesSync(context, { name: 'wikipedia_event_queue' })
    try { EventPlatform.queue = JSON.parse(EventPlatform.prefs.getSync('events', '[]') as string) as QueuedEvent[] }
    catch (_) { EventPlatform.queue = [] }
    EventPlatform.sessionId = EventPlatform.uuid()
    EventPlatform.timer = setInterval(() => { EventPlatform.flush().catch(() => {}) }, 30000)
    EventPlatform.refreshStreamConfigs().catch(() => {})
    EventPlatform.flush().catch(() => {})
  }

  private static async refreshStreamConfigs(): Promise<void> {
    const query = new Map<string, string>([['action', 'streamconfigs']])
    const result = await new MediaWikiService(new WikiSite('meta', 'meta.wikimedia.org')).query(query)
    const configs = JSON.parse(result.body) as StreamConfigs
    const config = configs.streams?.['product_metrics.app_base']
    if (!config) return
    EventPlatform.testKitchenSample = config.sample?.rate ?? 1
    const logging = (config.destination_event_service ?? '').includes('logging')
    EventPlatform.testKitchenDestination = EventPlatform.destination(logging ? 'mediawiki.testkitchen' :
      'product_metrics.app_base')
    EventPlatform.queue = EventPlatform.queue.filter((item: QueuedEvent) =>
      item.destination !== 'pending:testkitchen' || Math.random() <= EventPlatform.testKitchenSample)
    EventPlatform.queue.forEach((item: QueuedEvent) => {
      if (item.destination === 'pending:testkitchen') item.destination = EventPlatform.testKitchenDestination
    })
    EventPlatform.prefs?.putSync('events', JSON.stringify(EventPlatform.queue))
    EventPlatform.prefs?.flushSync()
    EventPlatform.flush().catch(() => {})
  }

  private static uuid(): string {
    return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (char: string) => {
      const number = Math.floor(Math.random() * 16)
      return (char === 'x' ? number : (number & 3) | 8).toString(16)
    })
  }

  private static destination(stream: string): string {
    const settings = EventPlatform.context ?
      preferences.getPreferencesSync(EventPlatform.context, { name: 'org.wikipedia.alpha_preferences' }) : undefined
    const configured = settings?.getSync('eventServiceUri', '') as string ?? ''
    if (configured) return configured
    const isDev = settings?.getSync('isDevRelease', false) as boolean ?? false
    const host = stream.startsWith('mediawiki.') ? 'intake-logging' : 'intake-analytics'
    return isDev ? `https://${host}.wikimedia.beta.wmflabs.org:443/v1/events` :
      `https://${host}.wikimedia.org:443/v1/events?hasty=true`
  }

  private static enqueue(destination: string, body: string): void {
    if (EventPlatform.queue.length >= 1000) EventPlatform.queue = EventPlatform.queue.slice(-999)
    EventPlatform.queue.push({ destination: destination, body: body } as QueuedEvent)
    EventPlatform.prefs?.putSync('events', JSON.stringify(EventPlatform.queue))
    EventPlatform.prefs?.flushSync()
    EventPlatform.flush().catch(() => {})
  }

  static async breadcrumb(context: common.UIAbilityContext, screen: string, action: string): Promise<void> {
    EventPlatform.open(context)
    const install = await CommunityPreferences.installationId(context)
    const languages = await CommunityPreferences.languages(context, ['en'])
    const event: BreadcrumbEvent = {
      $schema: '/analytics/mobile_apps/android_breadcrumbs_event/1.1.0',
      meta: { stream: 'android.breadcrumbs_event' }, dt: new Date().toISOString(),
      screen_name: screen, action: action, app_primary_language_code: languages[0] ?? 'en',
      app_session_id: EventPlatform.sessionId, app_install_id: install,
      is_anon: !mainShell.accountName, is_temp: mainShell.temporary
    }
    EventPlatform.enqueue(EventPlatform.destination(event.meta.stream), JSON.stringify(event))
  }

  // Test Kitchen events are sent only after remote stream and schema configuration is available.
  static testKitchen(context: common.UIAbilityContext, actionSource: string, action: string,
    elementId: string = '', subtype: string = ''): boolean {
    EventPlatform.open(context)
    if (EventPlatform.testKitchenDestination && Math.random() > EventPlatform.testKitchenSample) return false
    const settings = preferences.getPreferencesSync(context, { name: 'org.wikipedia.alpha_preferences' })
    let install = settings.getSync('readingAppInstallID', '') as string
    if (!install) {
      install = EventPlatform.uuid()
      settings.putSync('readingAppInstallID', install)
      settings.flushSync()
    }
    const languages = (settings.getSync('languageApp', 'en') as string).split(',')
    const language = languages[0] || 'en'
    const bundle = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT)
    const agent: TestKitchenAgent = {
      app_flavor: 'harmony', app_install_id: install, app_version: bundle.versionCode,
      app_version_name: `WikipediaApp/${bundle.versionName}`, client_platform: 'harmonyos',
      client_platform_family: 'app', device_language: language,
      release_status: settings.getSync('isDevRelease', false) ? 'dev' : 'prod'
    }
    const performer: TestKitchenPerformer = {
      is_logged_in: !!mainShell.accountName, is_temp: mainShell.temporary,
      session_id: EventPlatform.sessionId, language_primary: language,
      language_groups: languages.slice(0, 10).join(',')
    }
    const mediawiki: TestKitchenMediawiki = { database: `${language.replace(/-/g, '_')}wiki` }
    if (actionSource === 'feed_announce' && action === 'impression') {
      EventPlatform.funnelToken = EventPlatform.uuid()
      EventPlatform.funnelSequence = 0
    }
    const event: TestKitchenEvent = {
      $schema: '/analytics/product_metrics/app/base/2.0.0', meta: { stream: 'product_metrics.app_base' },
      dt: new Date().toISOString(),
      instrument_name: 'apps-home-feed', action: action, action_source: actionSource,
      element_id: elementId || undefined, action_subtype: subtype || undefined,
      funnel_name: actionSource === 'feed_announce' ? 'feed_announce' : undefined,
      funnel_entry_token: actionSource === 'feed_announce' ? EventPlatform.funnelToken : undefined,
      funnel_event_sequence_position: actionSource === 'feed_announce' ? EventPlatform.funnelSequence++ : undefined,
      agent: agent, performer: performer, mediawiki: mediawiki
    }
    EventPlatform.enqueue(EventPlatform.testKitchenDestination || 'pending:testkitchen', JSON.stringify(event))
    return true
  }

  static async flush(): Promise<void> {
    if (EventPlatform.flushing || !EventPlatform.queue.length || !EventPlatform.context) return
    EventPlatform.flushing = true
    try {
      while (EventPlatform.queue.some((item: QueuedEvent) => item.destination !== 'pending:testkitchen')) {
        const destination = EventPlatform.queue.find((item: QueuedEvent) => item.destination !== 'pending:testkitchen')?.destination ?? ''
        const batch = EventPlatform.queue.filter((item: QueuedEvent) => item.destination === destination).slice(0, 50)
        const host = destination.match(/^https?:\/\/([^/:?#]+)/)?.[1] ?? ''
        const install = await CommunityPreferences.installationId(EventPlatform.context)
        const languages = await CommunityPreferences.languages(EventPlatform.context, ['en'])
        await SecureCookieStore.open(EventPlatform.context)
        const headers: Record<string, string> = {
          'Content-Type': 'application/json', 'User-Agent': 'WikipediaApp/1.0 HarmonyOS',
          'X-WMF-UUID': install, 'Accept-Language': languages[0] ?? 'en'
        }
        const cookie = SecureCookieStore.cookieHeader(host)
        if (cookie) headers['Cookie'] = cookie
        const request = http.createHttp()
        try {
          const response = await request.request(destination, { method: http.RequestMethod.POST, header: headers,
            extraData: `[${batch.map((item: QueuedEvent) => item.body).join(',')}]`, readTimeout: 20000,
            connectTimeout: 20000, usingCache: false })
          if (response.responseCode === 207 || response.responseCode >= 400) return
          EventPlatform.queue = EventPlatform.queue.filter((item: QueuedEvent) => !batch.includes(item))
          EventPlatform.prefs?.putSync('events', JSON.stringify(EventPlatform.queue))
          EventPlatform.prefs?.flushSync()
        } finally { request.destroy() }
      }
    } finally { EventPlatform.flushing = false }
  }
}

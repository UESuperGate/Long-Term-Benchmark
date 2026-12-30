import { RoutePayload } from '../../launch/RoutePayload'
import { i18n } from '@kit.LocalizationKit'
import { EditTask, TaskProfile } from '../model/SuggestedEditsTasksPage/EditTask'
import { mainShell } from '../../launch/MainShell'
import { MediaWikiService } from '../../shared/MediaWikiService'
import { WikiSite } from '../../shared/WikiSite'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'

interface TaskUserInfo {
  editcount?: number
  rights?: string[]
  groups?: string[]
  blockedby?: string
  blockexpiry?: string
  registrationdate?: string
  registration?: string
}
interface TaskContribution { ns?: number; tags?: string[] }
interface TaskQuery { userinfo?: TaskUserInfo; usercontribs?: TaskContribution[] }
interface TaskResponse { query?: TaskQuery }

@ObservedV2
export class SuggestedEditsTasksPageViewModel {
  @Trace state: string = 'login'
  @Trace tasks: EditTask[] = []
  @Trace refreshing: boolean = false
  @Trace profile: TaskProfile = new TaskProfile()
  @Trace canTranslate: boolean = false
  @Trace sessionName: string = ''
  private request: number = 0
  private context?: common.UIAbilityContext

  bind(context: common.UIAbilityContext): void { this.context = context }

  async refresh(pull: boolean = false): Promise<void> {
    const request = ++this.request
    this.refreshing = pull
    this.state = 'loading'
    this.sessionName = mainShell.accountName || MediaWikiService.sessionUserName()
    if (!this.sessionName) {
      this.refreshing = false
      this.update()
      return
    }
    try {
      const prefs = this.context ? preferences.getPreferencesSync(this.context,
        { name: `${this.context.applicationInfo.name}_preferences` }) : undefined
      mainShell.unreadCount = prefs?.getSync('notificationUnreadCount', 0) as number ?? 0
      const languages = ((prefs?.getSync('languageApp', '') as string) ?? '').split(',').filter((code: string) => !!code)
      const language = languages[0] ?? i18n.System.getSystemLanguage().split('-')[0]
      const sites: WikiSite[] = [new WikiSite(language), WikiSite.fromUrl('https://www.wikidata.org:443'),
        WikiSite.fromUrl('https://commons.wikimedia.org:443')]
      const responses = await Promise.all(sites.map(async (site: WikiSite, index: number): Promise<TaskResponse> => {
        const params = new Map<string, string>([['action', 'query'], ['list', 'usercontribs'],
          ['ucprop', 'ids|title|timestamp|comment|size|flags|sizediff|tags'], ['meta', 'userinfo'],
          ['uiprop', 'groups|blockinfo|editcount|latestcontrib|rights|registrationdate'],
          ['ucuser', this.sessionName], ['uclimit', index === 0 ? '50' : '10']])
        if (index === 1) params.set('ucnamespace', '0')
        return JSON.parse((await new MediaWikiService(site).query(params)).body) as TaskResponse
      }))
      if (request !== this.request) return
      const home = responses[0].query?.userinfo
      const data = responses[1].query?.userinfo
      const commons = responses[2].query?.userinfo
      if (!home || !data || !commons) throw new Error('Missing contribution data')
      const profile = new TaskProfile()
      profile.languages = languages.length ? languages : [language]
      profile.home = home.editcount ?? 0
      profile.total = profile.home + (data.editcount ?? 0) + (commons.editcount ?? 0)
      const override = prefs?.getSync('suggestedEditsOverrideContribution', 0) as number ?? 0
      if (override > 0) profile.total = override
      profile.wikiBlock = this.activeBlock(home)
      profile.dataBlock = this.activeBlock(data)
      profile.commonsBlock = this.activeBlock(commons)
      const contributions = responses.flatMap((response: TaskResponse) => response.query?.usercontribs ?? [])
      const count = contributions.filter((entry: TaskContribution) => entry.ns === 0 &&
        (entry.tags ?? []).includes('mw-reverted')).length
      profile.revertLevel = contributions.length > 100 ? Math.ceil(count * 100 / contributions.length) : count
      const rights = home.rights ?? []
      const groups = home.groups ?? []
      const registration = Date.parse(home.registrationdate ?? home.registration ?? '')
      profile.patrol = language === 'ig' ? profile.home >= 500 &&
        Number.isFinite(registration) && Date.now() - registration > 30 * 86400000 :
        rights.includes('rollback') || groups.includes('sysop')
      profile.tagsIntro = prefs?.getSync('imageTagsOnboardingShown', true) as boolean ?? true
      profile.patrolIntroSeen = prefs?.getSync('recentEditsOnboardingShown', false) as boolean ?? false
      let pause = prefs?.getSync('suggestedEditsPauseDate', '') as string ?? ''
      const previousReverts = prefs?.getSync('suggestedEditsPauseReverts', 0) as number ?? 0
      if (profile.revertLevel > 5 && count > previousReverts) {
        const now = new Date()
        pause = `${now.getFullYear()}${String(now.getMonth() + 1).padStart(2, '0')}${String(now.getDate()).padStart(2, '0')}` +
          `${String(now.getHours()).padStart(2, '0')}${String(now.getMinutes()).padStart(2, '0')}${String(now.getSeconds()).padStart(2, '0')}`
        prefs?.putSync('suggestedEditsPauseDate', pause)
        prefs?.putSync('suggestedEditsPauseReverts', count)
        prefs?.flush()
      }
      if (pause && pause !== '19700101000000') {
        if (!/^\d{14}$/.test(pause)) throw new Error('Invalid pause date')
        const began = new Date(Number(pause.substring(0, 4)), Number(pause.substring(4, 6)) - 1,
          Number(pause.substring(6, 8)), Number(pause.substring(8, 10)), Number(pause.substring(10, 12)),
          Number(pause.substring(12, 14)))
        began.setDate(began.getDate() + 7)
        if (Date.now() > began.getTime()) {
          prefs?.putSync('suggestedEditsPauseDate', '19700101000000')
          prefs?.flush()
        } else profile.pauseUntil = began.toLocaleDateString()
      }
      this.profile = profile
    } catch (error) {
      if (request !== this.request) return
      this.profile.error = `${error}`
    }
    if (request !== this.request) return
    this.refreshing = false
    this.update()
  }

  update(): void {
    this.tasks = []
    if (!this.sessionName) {
      this.state = 'login'
      return
    }
    const p = this.profile
    const lang = p.languages[0] ?? i18n.System.getSystemLanguage().split('-')[0]
    this.canTranslate = p.languages.length >= 2
    if (p.error) {
      this.state = 'error'
      return
    }
    if (!lang.startsWith('test')) {
      if (lang === 'en' && p.total < 3) {
        this.state = 'gate'
        return
      }
      if (p.revertLevel > 7 || p.pauseUntil) {
        this.state = p.revertLevel > 7 ? 'disabled' : 'paused'
        return
      }
    }
    const tasks: EditTask[] = []
    if (p.patrol && !p.wikiBlock) {
      tasks.push({ action: 'PATROL', title: $r('app.string.suggested_edits_edit_patrol'),
        description: $r('app.string.suggested_edits_edit_patrol_hint'), icon: $r('app.media.ic_patrol_24'),
        fresh: !p.patrolIntroSeen })
      if (this.context) {
        const prefs = preferences.getPreferencesSync(this.context, { name: `${this.context.applicationInfo.name}_preferences` })
        prefs.putSync('filterRecentEditsWikiCode', lang)
        prefs.flush()
      }
    }
    const local = lang === 'en' || lang.startsWith('test')
    if (p.total > (local ? 50 : 3) && !(local ? p.wikiBlock : p.dataBlock)) {
      tasks.push({ action: 'ADD_DESCRIPTION', title: $r('app.string.description_edit_tutorial_title_descriptions'),
        description: $r('app.string.suggested_edits_add_descriptions_task_detail'),
        icon: $r('app.media.ic_article_ltr_ooui'),
        translate: p.total < 50 && p.languages.includes('en') ? undefined : 'TRANSLATE_DESCRIPTION' })
    }
    if ((lang === 'de' ? p.home : p.total) > 50 && p.supportsImages && !p.wikiBlock) {
      tasks.push({ action: 'IMAGE_RECOMMENDATIONS',
        title: $r('app.string.suggested_edits_image_recommendations_task_title'),
        description: $r('app.string.suggested_edits_image_recommendations_task_detail'),
        icon: $r('app.media.ic_add_image') })
    }
    if (!p.commonsBlock) {
      tasks.push({ action: 'ADD_CAPTION', title: $r('app.string.suggested_edits_image_captions'),
        description: $r('app.string.suggested_edits_image_captions_task_detail'),
        icon: $r('app.media.ic_image_caption'), translate: 'TRANSLATE_CAPTION' })
      tasks.push({ action: 'ADD_IMAGE_TAGS', title: $r('app.string.suggested_edits_image_tags'),
        description: $r('app.string.suggested_edits_image_tags_task_detail'), icon: $r('app.media.ic_image_tag') })
    }
    this.tasks = tasks
    this.state = tasks.length === 0 && p.wikiBlock ? 'blocked' : p.total === 0 ? 'welcome' : 'tasks'
  }

  private activeBlock(user: TaskUserInfo): string {
    if (!user.blockedby || !user.blockexpiry) return ''
    if (user.blockexpiry === 'infinity' || user.blockexpiry === 'infinite') return user.blockedby
    const expires = Date.parse(user.blockexpiry)
    if (!Number.isFinite(expires)) throw new Error('Invalid block expiry')
    return expires > Date.now() ? user.blockedby : ''
  }

  previewWelcome(): void {
    this.profile.total = 0
    this.update()
  }

  login(stack: NavPathStack): void {
    stack.pushPathByName('LoginPage', { login_request_source: 'suggestededits', create_account_first: true } as RoutePayload,
      (info: PopInfo) => {
        if (info.result === 1 || info.result === true) {
          this.refresh()
        }
      })
  }

  select(stack: NavPathStack, action: string): void {
    if (action.startsWith('TRANSLATE_') && !this.canTranslate) {
      stack.pushPathByName('WikipediaLanguagesPage', { invokeSource: 'SUGGESTED_EDITS' } as RoutePayload, () => this.refresh())
    } else if (action === 'PATROL') {
      stack.pushPathByName('SuggestedEditsRecentEditsPage', undefined)
    } else if (action === 'ADD_IMAGE_TAGS' && this.profile.tagsIntro) {
      stack.pushPathByName('SuggestedEditsImageTagsOnboardingPage', undefined, (info: PopInfo) => {
        if (info.result === true || info.result === -1) {
          this.profile.tagsIntro = false
          stack.pushPathByName('SuggestionsPage', { intentAction: action } as RoutePayload)
        }
      })
    } else {
      stack.pushPathByName('SuggestionsPage', { intentAction: action } as RoutePayload)
    }
  }
}

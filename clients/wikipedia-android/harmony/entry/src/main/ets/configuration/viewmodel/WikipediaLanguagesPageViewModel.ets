import { i18n } from '@kit.LocalizationKit'
import { AddLanguageResult, LanguageRequest, LanguageSelection } from '../model/WikipediaLanguagesPage/LanguageResults'
import { common } from '@kit.AbilityKit'
import { SettingsStore } from '../model/SettingsStore'

@ObservedV2
export class WikipediaLanguageList {
  @Trace codes: string[] = this.defaults()
  private context?: common.UIAbilityContext

  load(context: common.UIAbilityContext): void {
    this.context = context
    const saved = SettingsStore.readString(context, 'languageApp')
    if (saved) this.codes = saved.split(',').map((code: string) => code.trim()).filter((code: string) => !!code)
  }

  save(): void {
    if (this.context) SettingsStore.write(this.context, 'languageApp', this.codes.join(','))
  }

  private defaults(): string[] {
    const languages: string[] = []
    const preferred = i18n.System.getPreferredLanguageList()
    if (!preferred.length) {
      preferred.push(i18n.System.getSystemLanguage())
    }
    preferred.forEach((locale: string) => {
      let code = locale.split('-')[0]
      if (code === 'zh') {
        const region = locale.toLowerCase().split('-').pop() ?? ''
        code = ['cn', 'sg', 'my', 'hk', 'mo', 'tw'].includes(region) ? 'zh-' + region :
          (locale.includes('Hans') ? 'zh-hans' : 'zh-hant')
      } else if (code === 'yue') {
        code = 'zh-yue'
      }
      if (!languages.includes(code)) {
        languages.push(code)
      }
    })
    return languages.slice(0, 8)
  }

  // SETTER-UNUSED: AddLanguagesListActivity.kt:54 calls this shared mock from AddLanguagesListPage.
  add(code: string): void {
    if (code && code !== this.codes[0]) {
      this.codes = this.codes.filter((item: string) => item !== code).concat(code)
      this.save()
    }
  }

  title(code: string): string {
    const name = i18n.System.getDisplayLanguage(code, code) || code
    return name.charAt(0).toUpperCase() + name.slice(1)
  }
}

export const wikipediaLanguages: WikipediaLanguageList = new WikipediaLanguageList()

@ObservedV2
export class WikipediaLanguagesPageViewModel {
  @Trace list: WikipediaLanguageList = wikipediaLanguages
  @Trace editing: boolean = false
  @Trace selected: string[] = []
  @Trace dialog: boolean = false
  @Trace dragging: number = -1
  @Trace offset: number = 0
  private source: string = ''
  private initial: string = ''
  private interactions: number = 0
  private searched: boolean = false
  private stack: NavPathStack = new NavPathStack()
  private context?: common.UIAbilityContext
  private onboardingCodes?: string[]

  ready(ctx: NavDestinationContext, context: common.UIAbilityContext): void {
    this.stack = ctx.pathStack
    this.context = context
    this.list.load(context)
    const request = ctx.pathInfo.param as LanguageRequest | undefined
    this.source = request?.invokeSource ?? ''
    if (this.source === 'ONBOARDING_DIALOG' && request?.appLanguageCodes) {
      this.onboardingCodes = request.appLanguageCodes
      this.list.codes = request.appLanguageCodes.slice()
    }
    this.initial = this.list.codes.join(',')
  }

  addLanguage(): void {
    this.stack.pushPathByName('AddLanguagesListPage', undefined, (info: PopInfo) => {
      const result = info.result as AddLanguageResult
      if (result) {
        this.interactions += result.addLanguageInteractions ?? 0
        this.searched = this.searched || result.languageSearched
        if (this.context) this.list.load(this.context)
      }
    })
  }

  back(): void {
    if (this.dialog) {
      this.dialog = false
    } else if (this.editing) {
      this.editing = false
      this.selected = []
    } else if (this.onboardingCodes) {
      this.onboardingCodes.splice(0, this.onboardingCodes.length, ...this.list.codes)
      this.stack.pop()
    } else if (this.source === 'SETTINGS' && this.initial !== this.list.codes.join(',')) {
      this.stack.pop(1)
    } else {
      this.stack.pop()
    }
  }

  click(code: string): void {
    if (this.editing) {
      this.toggle(code)
    } else if (['SEARCH', 'TALK_TOPICS_ACTIVITY', 'USER_CONTRIB_ACTIVITY'].includes(this.source)) {
      const result: LanguageSelection = { activityResultLangPositionData: this.list.codes.indexOf(code) }
      this.stack.pop(result)
    }
  }

  toggle(code: string): void {
    this.editing = true
    this.selected = this.selected.includes(code) ?
      this.selected.filter((item: string) => item !== code) : this.selected.concat(code)
  }

  confirm(): void {
    this.dialog = false
    if (this.selected.length && this.selected.length < this.list.codes.length) {
      this.list.codes = this.list.codes.filter((item: string) => !this.selected.includes(item))
      this.list.save()
      this.interactions++
      this.selected = []
      this.editing = false
    }
  }

  destination(): number {
    return Math.max(0, Math.min(this.list.codes.length - 1, this.dragging + Math.round(this.offset / 48)))
  }

  shift(index: number): number {
    if (this.dragging < 0) {
      return 0
    }
    if (index === this.dragging) {
      return this.offset
    }
    if (index > this.dragging && index <= this.destination()) {
      return -48
    }
    return index < this.dragging && index >= this.destination() ? 48 : 0
  }

  finishDrag(): void {
    if (this.dragging >= 0) {
      const codes = this.list.codes.slice()
      const moved = codes.splice(this.dragging, 1)
      codes.splice(this.destination(), 0, moved[0])
      this.list.codes = codes
      this.list.save()
      this.interactions++
    }
    this.dragging = -1
    this.offset = 0
  }
}

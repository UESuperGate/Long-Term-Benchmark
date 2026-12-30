import { RandomArticle, RandomArgs, previews } from '../model/RandomPage/RandomArticle'
import { SettingsStore } from '../../configuration/model/SettingsStore'
import { common } from '@kit.AbilityKit'

// TODO(data-layer) Prefs.randomizerShakePromptShown and readingListPageDao
const savedTitles: Set<string> = new Set<string>()

@ObservedV2
export class RandomPageViewModel {
  @Trace showPrompt: boolean = true
  private context?: common.UIAbilityContext
  @Trace articles: RandomArticle[] = []
  @Trace slots: number[] = [0, 1]
  @Trace current: number = 0
  @Trace error?: ResourceStr
  @Trace saved: boolean = false
  invokeSource: string = 'RANDOM_ACTIVITY'
  private samples: RandomArticle[] = []
  private loading: boolean = false
  private impact: number = 0
  private lastShake: number = 0

  start(args?: RandomArgs, context?: common.UIAbilityContext): void {
    this.context = context
    if (context) this.showPrompt = !SettingsStore.readBoolean(context, 'randomizerShakePromptShown', false)
    this.invokeSource = args?.invokeSource ?? this.invokeSource
    this.samples = previews(args?.wikiSite ?? 'en.wikipedia.org')
    this.load()
  }

  dismiss(): void {
    if (this.context) SettingsStore.write(this.context, 'randomizerShakePromptShown', true)
    this.showPrompt = false
  }

  select(index: number): void {
    this.current = index
    this.refreshSaved()
    if (index + 1 >= this.slots.length) {
      this.slots.push(index + 1)
    }
    if (this.error === undefined && index + 1 >= this.articles.length - 5) {
      this.load()
    }
  }

  load(failure?: ResourceStr): void {
    if (this.loading) {
      return
    }
    this.loading = true
    this.error = undefined
    // TODO(data-layer) Replace the local batch with RandomClient.getRandomPages.
    setTimeout(() => {
      this.loading = false
      if (failure !== undefined || this.samples.length === 0) {
        this.error = failure || $r('app.string.error_message_generic')
        return
      }
      const batch: RandomArticle[] = []
      for (let i = 0; i < 10; i++) {
        const previous = i === 0 ? this.articles[this.articles.length - 1] : batch[i - 1]
        const choices = this.samples.filter((item: RandomArticle) => item !== previous)
        batch.push(choices[Math.floor(Math.random() * choices.length)] ?? this.samples[0])
      }
      this.articles = this.articles.concat(batch)
      this.slots = this.articles.map((item: RandomArticle, index: number) => index)
      this.slots.push(this.articles.length)
      this.refreshSaved()
    }, 250)
  }

  refreshSaved(): void {
    const item = this.articles[this.current]
    this.saved = item !== undefined && savedTitles.has(item.text)
  }

  updateSaved(article: RandomArticle, saved: boolean): void {
    if (saved) {
      savedTitles.add(article.text)
    } else {
      savedTitles.delete(article.text)
    }
    this.refreshSaved()
  }

  resume(): void {
    this.impact = 0
    this.refreshSaved()
  }

  shake(x: number, y: number, z: number): boolean {
    const now = Date.now()
    if (Math.sqrt(x * x + y * y + z * z) - 9.80665 <= 12 || now - this.lastShake < 1000) {
      return false
    }
    if (this.impact === 0 || now - this.impact > 500) {
      this.impact = now
      return false
    }
    this.impact = 0
    this.lastShake = now
    return true
  }
}

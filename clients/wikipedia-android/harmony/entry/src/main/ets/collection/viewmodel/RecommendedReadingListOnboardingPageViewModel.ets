import { RecommendedSource, RecommendedSourceArgs, recommendedSourceSession } from '../model/RecommendedReadingListOnboardingPage/SourceSelectionState'
import { CollectionStore } from '../model/CollectionStore'

@ObservedV2
export class RecommendedReadingListOnboardingPageViewModel {
  @Trace fromSettings: boolean = false
  @Trace status: 'ready' | 'loading' | 'error' = 'ready'
  @Trace savedEnabled: boolean = false
  @Trace historyEnabled: boolean = false
  @Trace selected: RecommendedSource = 'INTERESTS'
  @Trace saved: RecommendedSource = 'INTERESTS'
  @Trace pending: RecommendedSource = 'INTERESTS'
  @Trace confirmVisible: boolean = false

  init(args: RecommendedSourceArgs): void {
    this.fromSettings = args.fromSettings ?? false
    this.status = args.state ?? 'ready'
    this.savedEnabled = CollectionStore.readArticles().length > 0 || (args.savedPageCount ?? 0) > 0
    this.historyEnabled = CollectionStore.readHistory().length > 0 || (args.historyCount ?? 0) > 0
    this.saved = (CollectionStore.getString('recommendedReadingListSource',
      args.selectedSource ?? recommendedSourceSession.source) as RecommendedSource)
    this.selected = this.saved
  }

  choose(source: RecommendedSource): void {
    if (this.fromSettings && source !== this.saved) {
      this.pending = source
      this.confirmVisible = true
    } else {
      this.selected = source
    }
  }

  confirmAdjust(): RecommendedSource {
    this.selected = this.pending
    this.saved = this.pending
    recommendedSourceSession.source = this.saved
    CollectionStore.setString('recommendedReadingListSource', this.saved)
    this.confirmVisible = false
    return this.selected
  }

  save(): RecommendedSource {
    this.saved = this.selected
    recommendedSourceSession.source = this.saved
    CollectionStore.setString('recommendedReadingListSource', this.saved)
    if (!this.fromSettings && this.saved !== 'INTERESTS') {
      CollectionStore.setBoolean('recommendedReadingListEnabled', true)
    }
    return this.saved
  }

  retry(): void {
    this.status = 'loading'
    this.savedEnabled = CollectionStore.readArticles().length > 0
    this.historyEnabled = CollectionStore.readHistory().length > 0
    this.status = 'ready'
  }
}

import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { i18n } from '@kit.LocalizationKit'

export interface RecentEditsFilterOption {
  id: string;
  title: ResourceStr;
  description?: ResourceStr;
  multiple: boolean;
}

export interface RecentEditsFilterSection {
  title: ResourceStr;
  options: RecentEditsFilterOption[];
}

// Mirrors SuggestedEditsRecentEditsFilterTypes and filterListWithHeaders().
export const recentEditsFilterSections: RecentEditsFilterSection[] = [
  { title: $r('app.string.patroller_tasks_filters_user_status_header'), options: [
    { id: 'unregistered', title: $r('app.string.patroller_tasks_filters_user_status_unregistered'), description: $r('app.string.patroller_tasks_filters_user_status_unregistered_desc'), multiple: true },
    { id: 'registered', title: $r('app.string.patroller_tasks_filters_user_status_registered'), description: $r('app.string.patroller_tasks_filters_user_status_registered_desc'), multiple: true },
    { id: 'newcomers', title: $r('app.string.patroller_tasks_filters_user_status_newcomers'), description: $r('app.string.patroller_tasks_filters_user_status_newcomers_desc'), multiple: true },
    { id: 'learners', title: $r('app.string.patroller_tasks_filters_user_status_learners'), description: $r('app.string.patroller_tasks_filters_user_status_learners_desc'), multiple: true },
    { id: 'experiencedUsers', title: $r('app.string.patroller_tasks_filters_user_status_experienced'), description: $r('app.string.patroller_tasks_filters_user_status_experienced_desc'), multiple: true }
  ] },
  { title: $r('app.string.patroller_tasks_filters_latest_revisions_header'), options: [
    { id: 'latestRevision', title: $r('app.string.patroller_tasks_filters_latest_revisions_latest_revision'), multiple: false },
    { id: 'notLatestRevision', title: $r('app.string.patroller_tasks_filters_latest_revisions_not_latest_revision'), multiple: false }
  ] },
  { title: $r('app.string.patroller_tasks_filters_automated_contributions_header'), options: [
    { id: 'allEditors', title: $r('app.string.patroller_tasks_filters_all_text'), multiple: false },
    { id: 'bot', title: $r('app.string.patroller_tasks_filters_automated_contributions_bot'), multiple: false },
    { id: 'human', title: $r('app.string.patroller_tasks_filters_automated_contributions_human'), multiple: false }
  ] },
  { title: $r('app.string.patroller_tasks_filters_contribution_quality_header'), options: [
    { id: 'damagingGood', title: $r('app.string.patroller_tasks_filters_contribution_quality_good'), description: $r('app.string.patroller_tasks_filters_contribution_quality_good_desc'), multiple: true },
    { id: 'damagingMayProblems', title: $r('app.string.patroller_tasks_filters_contribution_quality_may_problems'), description: $r('app.string.patroller_tasks_filters_contribution_quality_may_problems_desc'), multiple: true },
    { id: 'damagingLikelyProblems', title: $r('app.string.patroller_tasks_filters_contribution_quality_likely_problems'), description: $r('app.string.patroller_tasks_filters_contribution_quality_likely_problems_desc'), multiple: true },
    { id: 'damagingBad', title: $r('app.string.patroller_tasks_filters_contribution_quality_bad'), description: $r('app.string.patroller_tasks_filters_contribution_quality_bad_desc'), multiple: true }
  ] },
  { title: $r('app.string.patroller_tasks_filters_user_intent_header'), options: [
    { id: 'goodfaithGood', title: $r('app.string.patroller_tasks_filters_user_intent_good'), description: $r('app.string.patroller_tasks_filters_user_intent_good_desc'), multiple: true },
    { id: 'goodfaithMayProblems', title: $r('app.string.patroller_tasks_filters_user_intent_may_problems'), description: $r('app.string.patroller_tasks_filters_user_intent_may_problems_desc'), multiple: true },
    { id: 'goodfaithLikelyProblems', title: $r('app.string.patroller_tasks_filters_user_intent_likely_problems'), description: $r('app.string.patroller_tasks_filters_user_intent_likely_problems_desc'), multiple: true },
    { id: 'goodfaithBad', title: $r('app.string.patroller_tasks_filters_user_intent_bad'), description: $r('app.string.patroller_tasks_filters_user_intent_bad_desc'), multiple: true }
  ] },
  { title: $r('app.string.patroller_tasks_filters_significance_header'), options: [
    { id: 'allEdits', title: $r('app.string.patroller_tasks_filters_all_text'), multiple: false },
    { id: 'minorEdits', title: $r('app.string.patroller_tasks_filters_significance_minor'), multiple: false },
    { id: 'nonMinorEdits', title: $r('app.string.patroller_tasks_filters_significance_edits'), multiple: false }
  ] }
];

const DEFAULT_CODES: string[] = ['allEdits', 'latestRevision', 'allEditors', 'unregistered', 'newcomers'];
const RADIO_GROUPS: string[][] = [
  ['allEdits', 'minorEdits', 'nonMinorEdits'],
  ['allEditors', 'bot', 'human'],
  ['latestRevision', 'notLatestRevision']
];

@ObservedV2
export class SuggestedEditsRecentEditsFilterPageViewModel {
  @Trace selectedCodes: string[] = [...DEFAULT_CODES];
  private prefs?: preferences.Preferences

  initialize(context: common.UIAbilityContext): void {
    this.prefs = preferences.getPreferencesSync(context, { name: `${context.applicationInfo.name}_preferences` })
    const raw = this.prefs.getSync('filterRecentEditsIncludedTypeCodes', '') as string
    if (!raw) {
      this.selectedCodes = [...DEFAULT_CODES]
      return
    }
    try {
      const values = JSON.parse(raw) as string[]
      this.selectedCodes = Array.isArray(values) ? Array.from(new Set(values.filter((value: string) => typeof value === 'string'))) : [...DEFAULT_CODES]
    } catch {
      this.selectedCodes = [...DEFAULT_CODES]
    }
  }

  private save(): void {
    this.prefs?.putSync('filterRecentEditsIncludedTypeCodes', JSON.stringify(this.selectedCodes))
    this.prefs?.flush()
  }

  isSelected(id: string): boolean {
    return this.selectedCodes.includes(id);
  }

  canReset(): boolean {
    return this.selectedCodes.length !== DEFAULT_CODES.length ||
      DEFAULT_CODES.some((id: string) => !this.selectedCodes.includes(id));
  }

  reset(): void {
    this.selectedCodes = [...DEFAULT_CODES];
    const language = (this.prefs?.getSync('languageApp', '') as string).split(',')[0] ||
      i18n.System.getSystemLanguage().split('-')[0]
    this.prefs?.putSync('filterRecentEditsWikiCode', language)
    this.save()
  }

  toggle(option: RecentEditsFilterOption): void {
    let next: string[] = this.selectedCodes.filter((id: string) => id !== option.id);
    if (option.multiple) {
      if (!this.isSelected(option.id)) {
        next.push(option.id);
      }
    } else {
      const group: string[] = RADIO_GROUPS.find((ids: string[]) => ids.includes(option.id)) || [];
      next = next.filter((id: string) => !group.includes(id));
      next.push(option.id);
    }
    this.selectedCodes = next;
    this.save()
  }
}


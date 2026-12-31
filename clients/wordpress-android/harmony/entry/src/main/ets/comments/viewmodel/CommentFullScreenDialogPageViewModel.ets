import { SiteRecord } from '../../persistence/model/SiteRecord';
import { suggestionRepository, UserSuggestion } from '../data/SuggestionRepository';

export interface MentionEditResult {
  text: string;
  caret: number;
}

@ObservedV2
export class CommentFullScreenDialogPageViewModel {
  @Trace suggestions: UserSuggestion[] = [];
  @Trace mentionQuery: string = '';

  async prepare(site: SiteRecord | undefined): Promise<void> {
    if (site === undefined) {
      return;
    }
    await suggestionRepository.ensureLoaded(site);
  }

  updateMention(text: string, caret: number): void {
    const slice = text.substring(0, caret);
    const match = slice.match(/@([A-Za-z0-9_]{0,32})$/);
    if (match === null) {
      this.mentionQuery = '';
      this.suggestions = [];
      return;
    }
    this.mentionQuery = match[1];
  }

  filtered(site: SiteRecord | undefined): UserSuggestion[] {
    if (site === undefined || this.mentionQuery.length === 0) {
      return [];
    }
    return suggestionRepository.matchPrefix(site, this.mentionQuery).slice(0, 8);
  }

  applyMention(text: string, caret: number, login: string): MentionEditResult {
    const slice = text.substring(0, caret);
    const match = slice.match(/@([A-Za-z0-9_]{0,32})$/);
    if (match === null) {
      const unchanged: MentionEditResult = { text, caret };
      return unchanged;
    }
    const start = caret - match[0].length;
    const next = `${text.substring(0, start)}@${login} ${text.substring(caret)}`;
    const nextCaret = start + login.length + 2;
    const updated: MentionEditResult = { text: next, caret: nextCaret };
    return updated;
  }
}
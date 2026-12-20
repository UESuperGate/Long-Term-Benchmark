// Ported from org.wikipedia.suggestededits.*
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).
import { ImageUrlUtil } from './Util';

export interface ImageTagItem {
  wikidataId: string;
  label: string;
  description: string;
  isSelected: boolean;
}

export interface PageSummaryForEdit {
  title: string;
  lang: string;
  displayTitle: string;
  description: string;
  thumbnailUrl: string;
  extract: string;
  timestamp: string;
  user: string;
}

export type SuggestedEditActionType = 'add_description' | 'translate_description' | 'add_caption' | 'image_tags';

export const PREFERRED_CARD_THUMBNAIL_SIZE: number = 800;

export function preferredSuggestionThumbUrl(thumbnailUrl: string): string {
  return ImageUrlUtil.getUrlForPreferredSize(thumbnailUrl, PREFERRED_CARD_THUMBNAIL_SIZE);
}

export function canSubmitSuggestedTags(tags: ImageTagItem[]): boolean {
  return tags.some((tag: ImageTagItem) => tag.isSelected);
}

export function toggleImageTagSelection(tags: ImageTagItem[], wikidataId: string): ImageTagItem[] {
  return tags.map((tag: ImageTagItem): ImageTagItem => ({
    wikidataId: tag.wikidataId,
    label: tag.label,
    description: tag.description,
    isSelected: tag.wikidataId === wikidataId ? !tag.isSelected : tag.isSelected,
  }));
}

export class EditingSuggestionsQueue {
  private items: PageSummaryForEdit[];
  private cursor: number = 0;

  constructor(items: PageSummaryForEdit[] = []) {
    this.items = items.slice();
  }

  enqueue(items: PageSummaryForEdit[]): void {
    items.forEach((item: PageSummaryForEdit) => this.items.push(item));
  }

  current(): PageSummaryForEdit | null {
    return this.cursor >= 0 && this.cursor < this.items.length ? this.items[this.cursor] : null;
  }

  next(): PageSummaryForEdit | null {
    if (this.cursor + 1 < this.items.length) {
      this.cursor++;
    }
    return this.current();
  }

  previous(): PageSummaryForEdit | null {
    if (this.cursor > 0) {
      this.cursor--;
    }
    return this.current();
  }

  remainingCount(): number {
    return Math.max(0, this.items.length - this.cursor);
  }
}

import { CommentFilter } from '../model/CommentFilter';

export class CommentBrowseSession {
  private ids: number[] = [];
  private filter: CommentFilter = CommentFilter.ALL;
  private loading: boolean = false;
  private exhausted: boolean = false;

  reset(ids: number[], filter: CommentFilter): void {
    this.ids = ids.slice();
    this.filter = filter;
    this.loading = false;
    this.exhausted = false;
  }

  getIds(): number[] {
    return this.ids.slice();
  }

  getFilter(): CommentFilter {
    return this.filter;
  }

  append(ids: number[]): void {
    for (let i = 0; i < ids.length; i++) {
      const id = ids[i];
      if (!this.ids.includes(id)) {
        this.ids.push(id);
      }
    }
  }

  setLoading(value: boolean): void {
    this.loading = value;
  }

  isLoading(): boolean {
    return this.loading;
  }

  markExhausted(): void {
    this.exhausted = true;
  }

  canLoadMore(): boolean {
    return !this.exhausted && !this.loading;
  }

  clear(): void {
    this.ids = [];
    this.exhausted = false;
    this.loading = false;
  }
}

export const commentBrowseSession: CommentBrowseSession = new CommentBrowseSession();
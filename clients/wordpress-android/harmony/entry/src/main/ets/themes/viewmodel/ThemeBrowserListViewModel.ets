import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { ThemeRecord } from '../model/ThemeRecord';
import { ThemeRepository } from '../repository/ThemeRepository';
import { filterThemesByName } from '../util/ThemeListBuilder';
import { screenshotUrlWithWidth } from '../util/ThemeWebUrlBuilder';
import { canActivatePremiumThemeDirectly } from '../util/ThemePlansConstants';

@ObservedV2
export class ThemeBrowserListViewModel {
  @Trace themes: ThemeRecord[] = [];
  @Trace visibleThemes: ThemeRecord[] = [];
  @Trace searchQuery: string = '';
  @Trace listState: string = 'content';
  @Trace imageWidth: number = 400;
  @Trace refreshing: boolean = false;
  private allThemes: ThemeRecord[] = [];
  private currentThemeId: string = '';
  private planId: number = 0;

  async loadImageWidth(): Promise<void> {
    this.imageWidth = await ThemeRepository.getThemeImageWidth();
  }

  setThemes(all: ThemeRecord[], currentThemeId: string, planId: number): void {
    this.allThemes = all;
    this.currentThemeId = currentThemeId;
    this.planId = planId;
    this.applyFilter();
    this.updateListState();
  }

  setRefreshing(value: boolean): void {
    this.refreshing = value;
    if (!value) {
      this.updateListState();
    }
  }

  onSearchChange(query: string): void {
    this.searchQuery = query;
    this.applyFilter();
    this.updateListState();
  }

  onSearchSubmit(query: string): void {
    this.searchQuery = query;
    this.applyFilter();
    this.updateListState();
  }

  private applyFilter(): void {
    this.visibleThemes = filterThemesByName(this.allThemes, this.searchQuery.trim());
    this.themes = this.visibleThemes;
  }

  private updateListState(): void {
    const hasThemes = this.allThemes.length > 0;
    const hasVisible = this.visibleThemes.length > 0;
    if (!hasThemes) {
      this.listState = isNetworkAvailable() ? 'empty' : 'offline';
      return;
    }
    if (!hasVisible && this.searchQuery.length > 0) {
      this.listState = 'no_match';
      return;
    }
    this.listState = 'content';
  }

  async updateColumnWidth(gridWidth: number, columns: number): Promise<void> {
    if (columns <= 0) {
      return;
    }
    const w = Math.floor(gridWidth / columns);
    if (w > this.imageWidth) {
      this.imageWidth = w;
      await ThemeRepository.setThemeImageWidthIfLarger(w);
    }
  }

  screenshotFor(theme: ThemeRecord): string {
    return screenshotUrlWithWidth(theme.screenshotUrl, this.imageWidth);
  }

  isCurrentTheme(themeId: string): boolean {
    return themeId === this.currentThemeId;
  }

  canDirectActivate(theme: ThemeRecord): boolean {
    if (theme.free) {
      return true;
    }
    return canActivatePremiumThemeDirectly(this.planId);
  }

  themeRowKey(theme: ThemeRecord): string {
    return `${theme.themeId}:${theme.name}:${theme.active}:${this.searchQuery}`;
  }

  async onPullRefresh(onHostRefresh: () => Promise<void>): Promise<boolean> {
    if (!isNetworkAvailable()) {
      this.listState = 'offline';
      this.refreshing = false;
      return false;
    }
    this.refreshing = true;
    await onHostRefresh();
    return true;
  }
}
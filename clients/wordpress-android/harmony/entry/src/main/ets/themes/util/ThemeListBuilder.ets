import { ThemeRecord } from '../model/ThemeRecord';
import { shouldShowPremiumThemes } from './ThemePlansConstants';

function moveActiveThemeToFront(themes: ThemeRecord[], currentThemeId: string): void {
  if (themes.length === 0 || currentThemeId.length === 0) {
    return;
  }
  let activeIndex = 0;
  for (let i = 0; i < themes.length; i++) {
    if (themes[i].themeId === currentThemeId) {
      themes[i].active = true;
      activeIndex = i;
      break;
    }
  }
  if (activeIndex > 0) {
    const item = themes.splice(activeIndex, 1)[0];
    themes.unshift(item);
  }
}

function removeNonActiveExternalThemes(themes: ThemeRecord[]): void {
  for (let i = themes.length - 1; i >= 0; i--) {
    if (themes[i].externalTheme && !themes[i].active) {
      themes.splice(i, 1);
    }
  }
}

function removeNonActivePremiumThemes(themes: ThemeRecord[]): void {
  for (let i = themes.length - 1; i >= 0; i--) {
    if (!themes[i].free && !themes[i].active) {
      themes.splice(i, 1);
    }
  }
}

function removeDuplicateThemes(wpComThemes: ThemeRecord[], uploadedThemes: ThemeRecord[]): void {
  if (wpComThemes.length === 0 || uploadedThemes.length === 0) {
    return;
  }
  for (const uploaded of uploadedThemes) {
    const baseId = uploaded.themeId.replace('-wpcom', '');
    for (let i = wpComThemes.length - 1; i >= 0; i--) {
      if (wpComThemes[i].themeId === baseId) {
        wpComThemes.splice(i, 1);
        break;
      }
    }
  }
}

export function buildWpComSiteThemeList(
  wpComThemes: ThemeRecord[],
  currentThemeId: string,
  planId: number
): ThemeRecord[] {
  const list = [...wpComThemes];
  removeNonActiveExternalThemes(list);
  moveActiveThemeToFront(list, currentThemeId);
  if (!shouldShowPremiumThemes(planId)) {
    removeNonActivePremiumThemes(list);
  }
  return list;
}

export function buildJetpackSiteThemeList(
  wpComThemes: ThemeRecord[],
  siteThemes: ThemeRecord[],
  currentThemeId: string
): ThemeRecord[] {
  const catalog = [...wpComThemes];
  const installed = [...siteThemes];
  removeNonActiveExternalThemes(catalog);
  moveActiveThemeToFront(installed, currentThemeId);
  removeNonActivePremiumThemes(catalog);
  removeDuplicateThemes(catalog, installed);
  return [...installed, ...catalog];
}

export function filterThemesByName(themes: ThemeRecord[], query: string): ThemeRecord[] {
  if (query.length === 0) {
    return themes;
  }
  const lc = query.toLowerCase();
  return themes.filter((t) => t.name.toLowerCase().includes(lc));
}
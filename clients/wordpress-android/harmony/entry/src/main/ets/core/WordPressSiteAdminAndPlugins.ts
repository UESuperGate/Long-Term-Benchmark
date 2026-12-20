// Ported from org.wordpress.android.{ui.activitylog, viewmodel.activitylog, ui.people, ui.plugins, viewmodel.plugins, ui.themes, ui.publicize, ui.social}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export interface ActivityLogEntry {
  activityId: string;
  summary: string;
  text: string;
  actorName: string;
  actorRole: string;
  rewindable: boolean;
  publishedIso: string;
}

export interface SitePersonItem {
  userId: number;
  displayName: string;
  username: string;
  role: 'administrator' | 'editor' | 'author' | 'contributor' | 'subscriber' | 'follower';
}

export interface SitePluginItem {
  slug: string;
  name: string;
  version: string;
  isActive: boolean;
  isAutoUpdateEnabled: boolean;
}

export interface SiteThemeItem {
  themeId: string;
  name: string;
  active: boolean;
  free: boolean;
}

export interface PublicizeConnectionItem {
  connectionId: number;
  service: string;
  externalName: string;
  enabled: boolean;
}

export function filterRewindableActivity(items: ActivityLogEntry[], onlyRewindable: boolean): ActivityLogEntry[] {
  return onlyRewindable ? items.filter((item: ActivityLogEntry) => item.rewindable) : items.slice();
}

export function filterPeopleByRole(people: SitePersonItem[], role: string): SitePersonItem[] {
  const clean = role.trim().toLowerCase();
  if (!clean || clean === 'all') {
    return people.slice();
  }
  return people.filter((person: SitePersonItem) => person.role === clean);
}

export function togglePluginActive(plugins: SitePluginItem[], slug: string): SitePluginItem[] {
  return plugins.map((p: SitePluginItem): SitePluginItem => ({
    slug: p.slug,
    name: p.name,
    version: p.version,
    isActive: p.slug === slug ? !p.isActive : p.isActive,
    isAutoUpdateEnabled: p.isAutoUpdateEnabled,
  }));
}

export function activateThemeById(themes: SiteThemeItem[], themeId: string): SiteThemeItem[] {
  return themes.map((t: SiteThemeItem): SiteThemeItem => ({
    themeId: t.themeId,
    name: t.name,
    active: t.themeId === themeId,
    free: t.free,
  }));
}

export function togglePublicizeConnection(items: PublicizeConnectionItem[], connectionId: number): PublicizeConnectionItem[] {
  return items.map((c: PublicizeConnectionItem): PublicizeConnectionItem => ({
    connectionId: c.connectionId,
    service: c.service,
    externalName: c.externalName,
    enabled: c.connectionId === connectionId ? !c.enabled : c.enabled,
  }));
}

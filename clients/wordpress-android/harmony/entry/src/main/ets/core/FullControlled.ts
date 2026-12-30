import { FullScope, newFullId } from './FullContract';
import { FullAdminDocument, FullSetting, FullPerson, FullPlugin, FullBackup } from './FullAdmin';
import { FullMySiteDocument, FullTheme } from './FullMySite';
import { FullJetpackDocument, FullConnection, FullJetpackBackup } from './FullReaderJetpack';

// Controlled service fixtures only. No account credentials, network calls or external side effects.
export interface FullControlledArticle {
  id: string; title: string; author: string; source: string; body: string;
  saved: boolean; liked: boolean; comments: string[];
}

export interface FullControlledReader {
  articles: FullControlledArticle[];
  tags: string[];
  muted: string[];
  reports: string[];
  reblogs: string[];
}

interface Input {
  key: string;
  group: string;
  label: string;
  value: string;
  themeId: string;
  email: string;
  role: string;
  personId: string;
  pluginId: string;
  backupId: string;
  service: string;
  connectionId: string;
  postId: string;
  goal: string;
  days: number;
  budget: string;
  code: string;
  requestId: string;
  tag: string;
  source: string;
  reason: string;
  note: string;
}

function setting(group: string, label: string, value: string): FullSetting {
  return { group: group, key: group.toLowerCase(), label: label, value: value, editable: true };
}

function localAdmin(scope: FullScope): FullAdminDocument {
  const name = 'Site ' + scope.siteId;
  const people: FullPerson[] = [];
  for (const kind of ['Users', 'Followers', 'Email followers']) {
    const alias = 'local' + scope.localId + '-' + (people.length + 1);
    people.push({ id: alias, name: alias, email: alias + '@example.invalid', kind: kind,
      status: 'Active', role: kind === 'Users' ? 'Author' : 'Subscriber' });
  }
  return {
    settings: [setting('General', 'Site title', name), setting('Writing', 'Default category', 'News'),
      setting('Discussion', 'Allow comments', 'Yes'), setting('Privacy', 'Visibility', 'Public'),
      setting('Account', 'Display name', 'Local editor'), setting('Theme', 'Appearance', 'System'),
      setting('Language', 'Interface language', 'English'), setting('Cache', 'Cache policy', 'Automatic')],
    people: people,
    plugins: [
      { id: 'index', name: 'Article index', description: 'Build a table of contents', installed: false, active: false, autoUpdate: false },
      { id: 'gallery', name: 'Gallery', description: 'Organize images by album', installed: true, active: true, autoUpdate: false }
    ],
    activity: [], backups: [{ id: 'initial', date: 'Local baseline', status: 'Ready', progress: 100, detail: name }],
    diagnostics: [
      { id: 'server', label: 'Server', status: 'Local', detail: name + ' · controlled provider' },
      { id: 'php', label: 'PHP', status: 'Simulated', detail: 'PHP 8.2 · memory limit 256 MB' }
    ]
  };
}

export function controlledRead(feature: string, scope: FullScope): string {
  if (feature === 'admin') return JSON.stringify(localAdmin(scope));
  if (feature === 'mysite') {
    const site: FullMySiteDocument = { activeTheme: 'paper', menus: [], themes: [
      { id: 'paper', name: 'Paper', description: 'A single column for essays', preview: '' },
      { id: 'grid', name: 'Studio', description: 'A visual portfolio grid', preview: '' }
    ] };
    return JSON.stringify(site);
  }
  if (feature === 'jetpack') {
    const tools: FullJetpackDocument = { backups: [
      { id: 'initial', date: 'Local baseline', status: 'Ready', progress: 100 }
    ], campaigns: [], scans: [], connections: [], qrRequest: null };
    return JSON.stringify(tools);
  }
  if (feature === 'reader') {
    const reader: FullControlledReader = { articles: [], tags: [], muted: [], reports: [], reblogs: [] };
    return JSON.stringify(reader);
  }
  return '{"items":[]}';
}

function requireInput(value: string): string {
  if (typeof value !== 'string' || !value.trim()) throw new Error('Complete the required fields');
  return value.trim();
}

function validEmail(email: string): boolean {
  if (email.length < 5 || email.length > 254 || email.indexOf(' ') >= 0) return false;
  const at = email.indexOf('@');
  if (at < 1 || at !== email.lastIndexOf('@')) return false;
  const domain = email.slice(at + 1);
  const dot = domain.lastIndexOf('.');
  return dot > 0 && dot < domain.length - 1 && !domain.startsWith('-') && !domain.endsWith('-');
}
function validRole(role: string): boolean {
  return role === 'Administrator' || role === 'Editor' || role === 'Author' || role === 'Contributor';
}

function changeAdmin(doc: FullAdminDocument, action: string, input: Input, now: string, scope: FullScope): void {
  let detail: string = '';
  let type: string = 'People';
  if (action === 'saveSetting') {
    const key = requireInput(input.key);
    const value = requireInput(input.value);
    const setting = doc.settings.find((row: FullSetting) => row.key === key);
    if (!setting || !setting.editable || setting.group !== input.group) throw new Error('Setting unavailable');
    if (setting.group === 'Theme' && value !== 'System' && value !== 'Light' && value !== 'Dark') throw new Error('Choose System, Light, or Dark');
    if (setting.group === 'Language' && value !== 'English' && value !== 'Chinese') throw new Error('Choose an available language');
    if (setting.group === 'Privacy' && value !== 'Public' && value !== 'Private') throw new Error('Choose Public or Private');
    if (setting.group === 'Discussion' && value !== 'Yes' && value !== 'No') throw new Error('Choose Yes or No');
    if (value.length > 160) throw new Error('Setting value is too long');
    setting.value = value; type = 'Setting'; detail = setting.label;
  } else if (action === 'clearCache') {
    type = 'Cache';
    detail = 'Cleared cached reads';
  } else if (action === 'invite') {
    const email = requireInput(input.email).toLowerCase();
    if (!validEmail(email)) throw new Error('Invalid email');
    if (!validRole(input.role)) throw new Error('Unsupported role');
    if (doc.people.some((p: FullPerson) => p.email.toLowerCase() === email)) throw new Error('Already a member or invited');
    doc.people.push({ id: 'invite-' + email, name: email, email: email, role: requireInput(input.role),
      kind: 'Invites', status: 'Pending' });
    detail = email;
  } else if (action === 'changeRole' || action === 'removePerson') {
    const index = doc.people.findIndex((p: FullPerson) => p.id === input.personId);
    if (index < 0) throw new Error('Member no longer available');
    detail = doc.people[index].email;
    if (action === 'removePerson') doc.people.splice(index, 1);
    else {
      if (!validRole(input.role) || doc.people[index].kind !== 'Users') throw new Error('Role cannot be changed');
      doc.people[index].role = input.role;
    }
  } else if (action === 'backup') {
    type = 'Backup';
    detail = 'Local settings and plugin configuration';
    doc.backups.unshift({ id: newFullId(), date: now, status: 'Ready', progress: 100, detail: detail,
      settings: doc.settings, plugins: doc.plugins });
    doc.backups = doc.backups.slice(0, 20);
  } else if (action === 'restoreBackup') {
    const index = doc.backups.findIndex((b: FullBackup) => b.id === input.backupId && b.status === 'Ready');
    if (index < 0) throw new Error('Backup unavailable');
    type = 'Backup';
    detail = doc.backups[index].date;
    const baseline = localAdmin(scope);
    doc.settings = doc.backups[index].settings || baseline.settings;
    doc.plugins = doc.backups[index].plugins || baseline.plugins;
    doc.backups[index].status = 'Simulated restore complete';
  } else {
    const index = doc.plugins.findIndex((p: FullPlugin) => p.id === input.pluginId);
    if (index < 0) throw new Error('Plugin unavailable');
    const plugin = doc.plugins[index];
    type = 'Plugins';
    detail = plugin.name;
    if (action === 'install' && !plugin.installed) plugin.installed = true;
    else if (!plugin.installed) throw new Error('Install the plugin first');
    else if (action === 'activate' && !plugin.active) plugin.active = true;
    else if (action === 'deactivate' && plugin.active) plugin.active = false;
    else if (action === 'autoUpdate') plugin.autoUpdate = !plugin.autoUpdate;
    else throw new Error('Invalid plugin transition');
  }
  doc.activity.unshift({ id: now + '-' + doc.activity.length, date: now, type: type, detail: action + ' · ' + detail });
}

function changeTools(doc: FullJetpackDocument, action: string, input: Input, now: string, scope: FullScope): void {
  if (action === 'backup') {
    doc.backups.unshift({ id: newFullId(), date: now, status: 'Ready', progress: 100, connections: doc.connections });
    doc.backups = doc.backups.slice(0, 20);
  } else if (action === 'restore') {
    const index = doc.backups.findIndex((b: FullJetpackBackup) => b.id === input.backupId && b.status === 'Ready');
    if (index < 0) throw new Error('Backup unavailable');
    doc.connections = doc.backups[index].connections || [];
    doc.backups[index].status = 'Simulated restore complete';
  } else if (action === 'scan') {
    doc.scans.unshift({ id: 'scan-' + doc.scans.length, date: now, status: 'Complete', issues: 0,
      detail: 'Controlled scan · no external server contacted' });
  } else if (action === 'connect') {
    const service = requireInput(input.service);
    if (doc.connections.some((c: FullConnection) => c.service.toLowerCase() === service.toLowerCase()))
      throw new Error('Already connected');
    doc.connections.push({ id: service, service: service, account: 'Local editor', status: 'Connected locally' });
  } else if (action === 'disconnect') {
    const index = doc.connections.findIndex((c: FullConnection) => c.id === input.connectionId);
    if (index < 0) throw new Error('Connection unavailable');
    doc.connections.splice(index, 1);
  } else if (action === 'blaze') {
    const budget = Number(input.budget);
    if (!Number.isFinite(budget) || budget <= 0 || !Number.isInteger(input.days) || input.days <= 0)
      throw new Error('Enter a positive budget and whole days');
    doc.campaigns.unshift({ id: 'campaign-' + doc.campaigns.length, postId: requireInput(input.postId),
      goal: requireInput(input.goal), budget: String(budget), days: input.days,
      status: 'Simulated', result: 'No charge or external promotion' });
  } else if (action === 'inspectQr') {
    if (input.code !== 'LOCAL-LOGIN') throw new Error('Invalid or expired local request');
    doc.qrRequest = { id: 'local-' + scope.localId + '-' + Date.now(), device: 'Local preview',
      location: 'Site ' + scope.siteId, status: 'Pending' };
  } else if (action === 'confirmQr') {
    const request = doc.qrRequest;
    if (request === null || request.id !== input.requestId || request.status !== 'Pending' ||
      Date.now() - Number(request.id.split('-').pop()) > 120000) throw new Error('Request invalid or expired');
    request.status = 'Confirmed locally';
  } else throw new Error('Unknown tool action');
}

function changeReader(doc: FullControlledReader, action: string, input: Input): void {
  if (action === 'followTag' || action === 'unfollowTag') {
    const tag = requireInput(input.tag).toLowerCase();
    doc.tags = doc.tags.filter((item: string) => item !== tag);
    if (action === 'followTag') doc.tags.push(tag);
  } else if (action === 'muteSource') {
    const source = requireInput(input.source);
    if (!doc.muted.includes(source)) doc.muted.push(source);
  } else if (action === 'reportPost') {
    doc.reports.push(requireInput(input.postId) + ' · ' + requireInput(input.reason));
  } else if (action === 'reblog') {
    doc.reblogs.push(requireInput(input.postId) + ' · ' + input.note);
  } else throw new Error('Unknown Reader action');
}

export function controlledAction(feature: string, action: string, payload: string, current: string,
  scope: FullScope): string {
  const input = JSON.parse(payload) as Input;
  const now = new Date().toISOString();
  const raw = current.length === 0 || current === '{"items":[]}' ? controlledRead(feature, scope) : current;
  if (feature === 'admin') {
    const admin = JSON.parse(raw) as FullAdminDocument;
    changeAdmin(admin, action, input, now, scope);
    return JSON.stringify(admin);
  }
  if (feature === 'mysite' && action === 'activateTheme') {
    const site = JSON.parse(raw) as FullMySiteDocument;
    if (!site.themes.some((t: FullTheme) => t.id === input.themeId)) throw new Error('Unknown theme');
    site.activeTheme = input.themeId;
    return JSON.stringify(site);
  }
  if (feature === 'jetpack') {
    const tools = JSON.parse(raw) as FullJetpackDocument;
    changeTools(tools, action, input, now, scope);
    return JSON.stringify(tools);
  }
  if (feature === 'reader') {
    const reader = JSON.parse(raw) as FullControlledReader;
    changeReader(reader, action, input);
    return JSON.stringify(reader);
  }
  throw new Error('Unsupported local operation');
}



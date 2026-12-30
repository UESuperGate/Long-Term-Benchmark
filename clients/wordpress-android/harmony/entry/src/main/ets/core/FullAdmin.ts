import { FullController } from './FullController';
import { FullDocumentPort } from './FullMySitePort';

export interface FullSetting { key: string; group: string; label: string; value: string; editable: boolean; }
export interface FullPerson { id: string; name: string; email: string; role: string; kind: string; status: string; }
export interface FullPlugin { id: string; name: string; description: string; installed: boolean; active: boolean; autoUpdate: boolean; }
export interface FullActivity { id: string; type: string; date: string; detail: string; }
export interface FullBackup {
  id: string; date: string; status: string; progress: number; detail: string;
  settings?: FullSetting[]; plugins?: FullPlugin[];
}
export interface FullDiagnostic { id: string; label: string; status: string; detail: string; }
export interface FullAdminDocument {
  settings: FullSetting[];
  people: FullPerson[];
  plugins: FullPlugin[];
  activity: FullActivity[];
  backups: FullBackup[];
  diagnostics: FullDiagnostic[];
}

export function adminDocument(raw: string | null): FullAdminDocument {
  if (raw === null) return { settings: [], people: [], plugins: [], activity: [], backups: [], diagnostics: [] };
  const doc: FullAdminDocument = JSON.parse(raw) as FullAdminDocument;
  return {
    settings: Array.isArray(doc.settings) ? doc.settings : [],
    people: Array.isArray(doc.people) ? doc.people : [],
    plugins: Array.isArray(doc.plugins) ? doc.plugins : [],
    activity: Array.isArray(doc.activity) ? doc.activity : [],
    backups: Array.isArray(doc.backups) ? doc.backups : [],
    diagnostics: Array.isArray(doc.diagnostics) ? doc.diagnostics : []
  };
}

export class FullAdminPort extends FullDocumentPort {
  constructor(controller: FullController) { super(controller, 'admin'); }
  document(): FullAdminDocument { return adminDocument(this.state().load.data); }

  async saveSetting(key: string, group: string, label: string, value: string): Promise<boolean> {
    if (key.trim().length === 0 || label.trim().length === 0) return false;
    return this.remote('saveSetting', JSON.stringify({ key: key, group: group, label: label, value: value }));
  }

  async invite(email: string, role: string): Promise<boolean> {
    if (!email.includes('@') || email.trim().length < 5 || role.trim().length === 0) return false;
    return this.remote('invite', JSON.stringify({ email: email.trim(), role: role }));
  }

  async changeRole(personId: string, role: string): Promise<boolean> {
    if (personId.length === 0 || role.length === 0) return false;
    return this.remote('changeRole', JSON.stringify({ personId: personId, role: role }));
  }

  async removePerson(personId: string): Promise<boolean> {
    if (personId.length === 0) return false;
    return this.remote('removePerson', JSON.stringify({ personId: personId }));
  }

  async pluginAction(pluginId: string, action: string): Promise<boolean> {
    if (pluginId.length === 0 || (action !== 'install' && action !== 'activate' && action !== 'deactivate' && action !== 'autoUpdate')) return false;
    return this.remote(action, JSON.stringify({ pluginId: pluginId }));
  }

  async restore(backupId: string): Promise<boolean> {
    if (backupId.length === 0) return false;
    return this.remote('restoreBackup', JSON.stringify({ backupId: backupId }));
  }
  async clearCache(): Promise<boolean> {
    const ok: boolean = await this.remote('clearCache', '{}');
    if (ok) { this.controller.clearCachedReads(); await this.retry(); }
    return ok;
  }
}

export function createFullAdminPort(controller: FullController): FullAdminPort { return new FullAdminPort(controller); }

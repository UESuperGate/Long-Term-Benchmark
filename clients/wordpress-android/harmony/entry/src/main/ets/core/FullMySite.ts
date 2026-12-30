import { newFullId } from './FullContract';
import { FullController } from './FullController';
import { FullDocumentPort } from './FullMySitePort';

export interface FullTheme { id: string; name: string; description: string; preview: string; }
export interface FullMenuItem { id: string; title: string; target: string; parentId: string; order: number; }
export interface FullMenu { id: string; name: string; description: string; location: string; items: FullMenuItem[]; }
export interface FullMySiteDocument {
  activeTheme: string; themes: FullTheme[]; menus: FullMenu[];
  design?: string; purpose?: string; domain?: string;
}

function validMenuParent(items: FullMenuItem[], itemId: string, parentId: string): boolean {
  if (parentId.length === 0) return true;
  let cursor: string = parentId;
  for (let depth: number = 0; depth <= items.length; depth++) {
    if (cursor === itemId) return false;
    let found: FullMenuItem | null = null;
    for (let item of items) if (item.id === cursor) { found = item; break; }
    if (found === null) return false;
    if (found.parentId.length === 0) return true;
    cursor = found.parentId;
  }
  return false;
}

export function mySiteDocument(raw: string | null): FullMySiteDocument {
  if (raw === null) return { activeTheme: '', themes: [], menus: [] };
  const value: FullMySiteDocument = JSON.parse(raw) as FullMySiteDocument;
  return {
    activeTheme: typeof value.activeTheme === 'string' ? value.activeTheme : '',
    themes: Array.isArray(value.themes) ? value.themes : [],
    menus: Array.isArray(value.menus) ? value.menus : [],
    design: value.design === undefined ? '' : value.design,
    purpose: value.purpose === undefined ? '' : value.purpose,
    domain: value.domain === undefined ? '' : value.domain
  };
}

export class FullMySitePort extends FullDocumentPort {
  private nextId: number = 0;
  constructor(controller: FullController) { super(controller, 'mysite'); }

  private initialDesign: string = '';
  private initialPurpose: string = '';
  private initialDomain: string = '';

  setCreationDefaults(design: string, purpose: string, domain: string): void {
    this.initialDesign = design;
    this.initialPurpose = purpose;
    this.initialDomain = domain;
  }

  document(): FullMySiteDocument {
    const doc = mySiteDocument(this.state().load.data);
    doc.design = doc.design || this.initialDesign;
    doc.purpose = doc.purpose || this.initialPurpose;
    doc.domain = doc.domain || this.initialDomain;
    return doc;
  }

  async saveCreationDetails(design: string, purpose: string, domain: string): Promise<boolean> {
    const doc: FullMySiteDocument = this.document();
    doc.design = design; doc.purpose = purpose; doc.domain = domain;
    return this.replace(JSON.stringify(doc));
  }

  private id(): string { this.nextId += 1; return newFullId() + '-' + String(this.nextId); }

  async saveMenu(menu: FullMenu): Promise<boolean> {
    if (menu.name.trim().length === 0) return false;
    const doc: FullMySiteDocument = this.document();
    const next: FullMenu[] = doc.menus.filter((row: FullMenu): boolean => row.id !== menu.id);
    next.push(menu);
    doc.menus = next;
    return this.replace(JSON.stringify(doc));
  }

  async createMenu(name: string, description: string, location: string): Promise<boolean> {
    if (name.trim().length === 0) return false;
    return this.saveMenu({ id: this.id(), name: name.trim(), description: description.trim(), location: location.trim(), items: [] });
  }

  async deleteMenu(id: string): Promise<boolean> {
    const doc: FullMySiteDocument = this.document();
    doc.menus = doc.menus.filter((row: FullMenu): boolean => row.id !== id);
    return this.replace(JSON.stringify(doc));
  }

  async addItem(menuId: string, title: string, target: string, parentId: string): Promise<boolean> {
    if (title.trim().length === 0 || target.trim().length === 0) return false;
    const doc: FullMySiteDocument = this.document();
    for (let menu of doc.menus) {
      if (menu.id === menuId) {
        if (!validMenuParent(menu.items, '', parentId)) return false;
        menu.items.push({ id: this.id(), title: title.trim(), target: target.trim(), parentId: parentId,
          order: menu.items.length });
        return this.replace(JSON.stringify(doc));
      }
    }
    return false;
  }

  async removeItem(menuId: string, itemId: string): Promise<boolean> {
    const doc: FullMySiteDocument = this.document();
    for (let menu of doc.menus) {
      if (menu.id === menuId) {
        menu.items = menu.items.filter((item: FullMenuItem): boolean => item.id !== itemId);
        return this.replace(JSON.stringify(doc));
      }
    }
    return false;
  }

  async updateItem(menuId: string, itemId: string, title: string, target: string, parentId: string): Promise<boolean> {
    if (title.trim().length === 0 || target.trim().length === 0 || itemId === parentId) return false;
    const doc: FullMySiteDocument = this.document();
    for (let menu of doc.menus) {
      if (menu.id !== menuId) continue;
      if (!validMenuParent(menu.items, itemId, parentId)) return false;
      for (let item of menu.items) {
        if (item.id !== itemId) continue;
        item.title = title.trim(); item.target = target.trim(); item.parentId = parentId;
        return this.replace(JSON.stringify(doc));
      }
    }
    return false;
  }

  async moveItem(menuId: string, itemId: string, delta: number): Promise<boolean> {
    const doc: FullMySiteDocument = this.document();
    for (let menu of doc.menus) {
      if (menu.id !== menuId) continue;
      const index: number = menu.items.findIndex((item: FullMenuItem): boolean => item.id === itemId);
      const next: number = index + delta;
      if (index < 0 || next < 0 || next >= menu.items.length) return false;
      const swap: FullMenuItem = menu.items[next];
      menu.items[next] = menu.items[index];
      menu.items[index] = swap;
      for (let n: number = 0; n < menu.items.length; n++) menu.items[n].order = n;
      return this.replace(JSON.stringify(doc));
    }
    return false;
  }

  async activateTheme(id: string): Promise<boolean> {
    const doc: FullMySiteDocument = this.document();
    if (!doc.themes.some((theme: FullTheme): boolean => theme.id === id)) return false;
    const ok: boolean = await this.remote('activateTheme', JSON.stringify({ themeId: id }));
    return ok;
  }
}

export function createFullMySitePort(controller: FullController): FullMySitePort { return new FullMySitePort(controller); }

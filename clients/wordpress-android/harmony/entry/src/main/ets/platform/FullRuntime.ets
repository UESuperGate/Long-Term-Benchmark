import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import http from '@ohos.net.http';
import util from '@ohos.util';
import { FullScope, sameFullScope } from '../core/FullContract';
import { FullController } from '../core/FullController';
import { FullSnapshotRepository, FullStorage, FullTransport } from '../core/FullSnapshot';

export interface FullGatewaySettings {
  endpoint: string;
  accountId: string;
  token?: string;
}
interface FullGatewayEnvelope {
  operation: string;
  feature: string;
  scope: FullScope;
  result: Object;
  writable?: boolean;
  deniedActions?: string[];
}
interface ScopedContentRow extends FullScope {
  id: string;
  title: string;
  body: string;
  status: string;
  author: string;
}
interface ContentResult {
  items: ScopedContentRow[];
}
function validateCollection(feature: string, result: Object, scope: FullScope): void {
  if (!['posts', 'media', 'notifications', 'comments'].includes(feature)) return;
  const rows = (result as ContentResult).items;
  if (!Array.isArray(rows)) throw new Error('Missing collection');
  const ids = new Set<string>();
  for (const row of rows) {
    if (!row || !sameFullScope(row, scope) || typeof row.id !== 'string' || !row.id || ids.has(row.id) ||
      typeof row.title !== 'string' || typeof row.body !== 'string' || typeof row.author !== 'string' ||
      typeof row.status !== 'string') throw new Error('Invalid or misdirected collection item');
    ids.add(row.id);
  }
}
interface FullGatewayRequest {
  operation: string;
  feature: string;
  scope: FullScope;
  query: string;
  action: string;
  payload: string;
  mutationId: string;
}
class FullPrivateStorage implements FullStorage {
  private path: string;
  constructor(path: string) { this.path = path; }
  read(): string {
    if (!fs.accessSync(this.path)) return '';
    const text = fs.readTextSync(this.path);
    if (text.trim().length === 0) throw new Error('Empty full workspace snapshot');
    return text;
  }
  write(value: string): void {
    const stage = this.path + '.tmp';
    const file = fs.openSync(stage, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.READ_WRITE);
    try {
      const bytes = new util.TextEncoder().encodeInto(value);
      let offset = 0;
      while (offset < bytes.length) {
        const count = fs.writeSync(file.fd, bytes.slice(offset).buffer);
        if (count <= 0) throw new Error('Could not save full workspace');
        offset += count;
      }
      fs.fsyncSync(file.fd);
    } finally { fs.closeSync(file); }
    fs.renameSync(stage, this.path);
  }
}
function validEndpoint(value: string): boolean {
  if (!value.startsWith('https://') || value.length > 512 || value.indexOf(' ') >= 0 ||
    value.indexOf('@') >= 0 || value.indexOf('#') >= 0 || value.indexOf('?') >= 0 ||
    value.indexOf('\\') >= 0) return false;
  const rest = value.slice(8);
  const slash = rest.indexOf('/');
  const authority = slash < 0 ? rest : rest.slice(0, slash);
  const path = slash < 0 ? '' : rest.slice(slash);
  const colon = authority.indexOf(':');
  const host = colon < 0 ? authority : authority.slice(0, colon);
  if (host.length < 3 || host.indexOf('.') <= 0 || host.indexOf('..') >= 0 ||
    host.startsWith('-') || host.endsWith('-') || host.endsWith('.')) return false;
  for (let i = 0; i < host.length; i++) {
    const c = host.charAt(i);
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
      (c >= '0' && c <= '9') || c === '-' || c === '.')) return false;
  }
  if (colon >= 0) {
    const port = authority.slice(colon + 1);
    if (port.length === 0 || port.length > 5) return false;
    for (let i = 0; i < port.length; i++) if (port.charAt(i) < '0' || port.charAt(i) > '9') return false;
    if (Number(port) < 1 || Number(port) > 65535) return false;
  }
  if (path.endsWith('/') || path.indexOf('//') >= 0 || path.indexOf('..') >= 0) return false;
  for (let i = 0; i < path.length; i++) {
    const c = path.charAt(i);
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
      (c >= '0' && c <= '9') || c === '-' || c === '_' || c === '/')) return false;
  }
  return true;
}
function validAccountId(value: string): boolean {
  if (value.length === 0 || value.length > 128) return false;
  for (let i = 0; i < value.length; i++) {
    const c = value.charAt(i);
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
      (c >= '0' && c <= '9') || c === '-' || c === '_')) return false;
  }
  return true;
}
class FullGateway implements FullTransport {
  private serial: number = 0;
  private latest: Map<string, number> = new Map<string, number>();
  private controller: FullController | null = null;
  private settings: FullGatewaySettings;
  constructor(settings: FullGatewaySettings) {
    this.settings = settings;
    if (!validEndpoint(settings.endpoint) || !validAccountId(settings.accountId) ||
      (settings.token !== undefined && (settings.token.length > 4096 ||
      settings.token.indexOf('\r') >= 0 || settings.token.indexOf('\n') >= 0))) {
      throw new Error('Invalid full gateway settings');
    }
  }
  bindController(controller: FullController): void { this.controller = controller; }
  async call(operation: string, scope: FullScope, feature: string, query: string,
    action: string, payload: string, mutationId: string): Promise<string> {
    if (scope.accountId !== this.settings.accountId ||
      (operation !== 'read' && operation !== 'mutate')) throw new Error('Invalid gateway scope');
    const ticket = ++this.serial;
    const generation = this.controller?.generation();
    this.latest.set(feature, ticket);
    const request: FullGatewayRequest = { operation: operation, feature: feature, scope: scope,
      query: query, action: action, payload: payload, mutationId: mutationId };
    const headers: Record<string, string> = { 'Content-Type': 'application/json', 'Accept': 'application/json',
      'X-WP-Account': scope.accountId, 'X-WP-Site': String(scope.siteId), 'X-WP-Local': String(scope.localId) };
    if (this.settings.token !== undefined && this.settings.token.length > 0)
      headers['Authorization'] = 'Bearer ' + this.settings.token;
    const client = http.createHttp();
    try {
      const reply = await client.request(this.settings.endpoint + '/' + operation, {
        method: http.RequestMethod.POST, header: headers, extraData: JSON.stringify(request),
        expectDataType: http.HttpDataType.STRING, usingCache: false,
        maxRedirects: 0, connectTimeout: 10000, readTimeout: 20000, maxLimit: 4194304
      });
      if (reply.responseCode < 200 || reply.responseCode >= 300 || typeof reply.result !== 'string' ||
        reply.result.length > 4194304) throw new Error('Full gateway failed (' + reply.responseCode + ')');
      const envelope = JSON.parse(reply.result as string) as FullGatewayEnvelope;
      if (envelope === null || envelope.scope === null || envelope.operation !== operation ||
        envelope.feature !== feature || envelope.scope.accountId !== scope.accountId ||
        envelope.scope.siteId !== scope.siteId || envelope.scope.localId !== scope.localId ||
        envelope.result === undefined || envelope.result === null ||
        typeof envelope.result !== 'object' || Array.isArray(envelope.result) ||
        (envelope.writable !== undefined && typeof envelope.writable !== 'boolean')) {
        throw new Error('Mismatched full gateway response');
      }
      validateCollection(feature, envelope.result, scope);
      const denied = envelope.deniedActions;
      if (denied !== undefined && (!Array.isArray(denied) || denied.some((name: string) => typeof name !== 'string')))
        throw new Error('Invalid gateway permissions');
      if (this.controller !== null && generation === this.controller.generation() && this.latest.get(feature) === ticket) {
        if (envelope.writable !== undefined) this.controller.setWritable(scope, feature, envelope.writable);
        if (denied !== undefined) this.controller.setDeniedActions(scope, feature, denied);
      }
      return JSON.stringify(envelope.result);
    } finally { client.destroy(); }
  }
}
export function createFullController(context: common.UIAbilityContext, changed: () => void): FullController {
  const dir = context.filesDir + '/';
  const configPath = dir + 'wp-full-gateway.json';
  let transport: FullTransport | null = null;
  let gateway: FullGateway | null = null;
  if (fs.accessSync(configPath)) {
    const config = JSON.parse(fs.readTextSync(configPath)) as FullGatewaySettings;
    gateway = new FullGateway(config);
    transport = gateway;
  }
  const controlledLocal = transport === null && !fs.accessSync(dir + 'wp-gateway.json');
  const fileName = controlledLocal ? 'wordpress-full-v1.json' : 'wordpress-full-service-v1.json';
  const repository = new FullSnapshotRepository(new FullPrivateStorage(dir + fileName), transport, controlledLocal);
  const controller = new FullController(repository, changed, transport !== null, controlledLocal);
  if (gateway !== null) gateway.bindController(controller);
  return controller;
}

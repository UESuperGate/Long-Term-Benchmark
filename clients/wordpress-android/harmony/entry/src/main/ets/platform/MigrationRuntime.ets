import common from '@ohos.app.ability.common';
import fs from '@ohos.file.fs';
import http from '@ohos.net.http';
import util from '@ohos.util';
import { MigrationTransport, Scope, SnapshotStorage } from '../core/MigrationContract';
import { StatefulMigrationProvider } from '../core/StatefulMigrationProvider';
import { MigrationController } from '../core/MigrationController';

export interface GatewaySettings {
  endpoint: string;
  accountId: string;
  token?: string;
}

interface GatewayEnvelope {
  operation: string;
  scope: Scope;
  result: Object;
}

// Each write replaces a complete private snapshot. The old file stays readable
// until all bytes have reached the staging file and fsync has succeeded.
export class PrivateSnapshot implements SnapshotStorage {
  private path: string;
  constructor(path: string) { this.path = path; }

  read(): string {
    if (!fs.accessSync(this.path)) return '';
    const data = fs.readTextSync(this.path);
    if (!data.trim()) throw new Error('Empty WordPress store. Restore the private snapshot before continuing.');
    return data;
  }

  write(value: string): void {
    const stage = this.path + '.tmp';
    const file = fs.openSync(stage, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.READ_WRITE);
    try {
      const bytes = new util.TextEncoder().encodeInto(value);
      let offset = 0;
      while (offset < bytes.length) {
        const n = fs.writeSync(file.fd, bytes.slice(offset).buffer);
        if (n <= 0) throw new Error('Could not save this workspace');
        offset += n;
      }
      fs.fsyncSync(file.fd);
    } finally {
      fs.closeSync(file);
    }
    fs.renameSync(stage, this.path);
  }
}

export class GatewayTransport implements MigrationTransport {
  private settings: GatewaySettings;
  constructor(settings: GatewaySettings) {
    this.settings = settings;
    if (!settings || typeof settings.endpoint !== 'string' ||
      !/^https:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?(\/[A-Za-z0-9_-]+)*$/.test(settings.endpoint) ||
      typeof settings.accountId !== 'string' || !/^[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}$/.test(settings.accountId) ||
      (settings.token !== undefined && (typeof settings.token !== 'string' || /[\r\n]/.test(settings.token)))) {
      throw new Error('Invalid private WordPress gateway settings');
    }
  }

  async call(operation: string, scope: Scope, payload: string): Promise<string> {
    if (scope.accountId !== this.settings.accountId || !/^[a-zA-Z][a-zA-Z0-9]*$/.test(operation)) {
      throw new Error('Invalid WordPress request context');
    }
    const headers: Record<string,string> = { 'Content-Type': 'application/json', 'Accept': 'application/json' };
    headers['X-WP-Account'] = scope.accountId;
    headers['X-WP-Site'] = String(scope.siteId);
    headers['X-WP-Local'] = String(scope.localId);
    if (this.settings.token) headers['Authorization'] = 'Bearer ' + this.settings.token;
    const client = http.createHttp();
    try {
      const reply = await client.request(this.settings.endpoint + '/' + operation, {
        method: http.RequestMethod.POST, header: headers, extraData: payload,
        expectDataType: http.HttpDataType.STRING, usingCache: false,
        maxRedirects: 0, connectTimeout: 10000, readTimeout: 20000, maxLimit: 4194304
      });
      if (reply.responseCode < 200 || reply.responseCode >= 300 || typeof reply.result !== 'string') {
        throw new Error('Gateway failed (' + reply.responseCode + ')');
      }
      const envelope = JSON.parse(reply.result as string) as GatewayEnvelope;
      if (!envelope || !envelope.scope || envelope.operation !== operation ||
        envelope.scope.accountId !== scope.accountId || envelope.scope.siteId !== scope.siteId ||
        envelope.scope.localId !== scope.localId || envelope.result === undefined || envelope.result === null) {
        throw new Error('Missing or mismatched WordPress response');
      }
      return JSON.stringify(envelope.result);
    } finally {
      client.destroy();
    }
  }
}

export function createMigration(context: common.UIAbilityContext, changed: () => void): MigrationController {
  const dir = context.filesDir + '/';
  const config = dir + 'wp-gateway.json';
  let account = 'local';
  let key = 'offline';
  let transport: MigrationTransport | null = null;
  if (fs.accessSync(config)) {
    const settings = JSON.parse(fs.readTextSync(config)) as GatewaySettings;
    transport = new GatewayTransport(settings);
    account = settings.accountId;
    key = encodeURIComponent(settings.endpoint) + '.' + account;
    if (key.length > 220) throw new Error('WordPress gateway address is too long');
  }
  const storage = new PrivateSnapshot(dir + 'wp-workspace-v1-' + key + '.json');
  return new MigrationController(new StatefulMigrationProvider(storage, transport), account, changed);
}

import { relationalStore } from '@kit.ArkData';
import { ScanStateRecord, ThreatRecord } from './model/ThreatRecord';
import { wordPressRdbStore } from './WordPressRdbStore';

const CREATE_SCAN_STATE: string =
  'CREATE TABLE IF NOT EXISTS scan_state (' +
  'local_site_id INTEGER PRIMARY KEY, remote_site_id INTEGER, scan_state TEXT, start_date INTEGER, ' +
  'duration INTEGER, progress INTEGER, reason TEXT, error TEXT, initial INTEGER, has_cloud INTEGER, ' +
  'has_valid_credentials INTEGER)';

const CREATE_THREAT_MODEL: string =
  'CREATE TABLE IF NOT EXISTS threat_model (' +
  '_id INTEGER PRIMARY KEY AUTOINCREMENT, local_site_id INTEGER, remote_site_id INTEGER, threat_id INTEGER, ' +
  'signature TEXT NOT NULL, description TEXT NOT NULL, status TEXT NOT NULL, first_detected INTEGER, ' +
  'fixed_on INTEGER, fixable_fixer TEXT, fixable_target TEXT, file_name TEXT, diff TEXT, extension TEXT, ' +
  'rows TEXT, context TEXT)';

export class ScanPersistence {
  async ensureTables(store: relationalStore.RdbStore): Promise<void> {
    await store.executeSql(CREATE_SCAN_STATE);
    await store.executeSql(CREATE_THREAT_MODEL);
  }

  async getScanState(localSiteId: number): Promise<ScanStateRecord | undefined> {
    const store = wordPressRdbStore.rdb();
    const predicates = new relationalStore.RdbPredicates('scan_state');
    predicates.equalTo('local_site_id', localSiteId);
    const rs = await store.query(predicates);
    try {
      if (!rs.goToNextRow()) {
        return undefined;
      }
      return ScanPersistence.readScanState(rs);
    } finally {
      rs.close();
    }
  }

  async replaceScanState(state: ScanStateRecord, threats: ThreatRecord[]): Promise<void> {
    const store = wordPressRdbStore.rdb();
    const localSiteId = state.localSiteId;
    const delState = new relationalStore.RdbPredicates('scan_state');
    delState.equalTo('local_site_id', localSiteId);
    await store.delete(delState);
    const delThreats = new relationalStore.RdbPredicates('threat_model');
    delThreats.equalTo('local_site_id', localSiteId);
    await store.delete(delThreats);
    await store.insert('scan_state', ScanPersistence.scanStateBucket(state));
    for (let i = 0; i < threats.length; i++) {
      await store.insert('threat_model', ScanPersistence.threatBucket(threats[i]));
    }
  }

  async upsertScanningState(localSiteId: number, remoteSiteId: number): Promise<void> {
    const existing = await this.getScanState(localSiteId);
    const record: ScanStateRecord = {
      localSiteId,
      remoteSiteId,
      state: 'SCANNING',
      startDate: Date.now(),
      duration: 0,
      progress: 0,
      reason: '',
      error: '',
      initial: false,
      hasCloud: existing?.hasCloud ?? false,
      hasValidCredentials: existing?.hasValidCredentials ?? false
    };
    const store = wordPressRdbStore.rdb();
    const del = new relationalStore.RdbPredicates('scan_state');
    del.equalTo('local_site_id', localSiteId);
    await store.delete(del);
    await store.insert('scan_state', ScanPersistence.scanStateBucket(record));
  }

  async listThreatsForSite(localSiteId: number, statuses?: string[]): Promise<ThreatRecord[]> {
    const store = wordPressRdbStore.rdb();
    const predicates = new relationalStore.RdbPredicates('threat_model');
    predicates.equalTo('local_site_id', localSiteId);
    const rs = await store.query(predicates);
    const out: ThreatRecord[] = [];
    try {
      while (rs.goToNextRow()) {
        const row = ScanPersistence.readThreat(rs);
        if (statuses === undefined) {
          out.push(row);
        } else {
          const normalized = row.status.toLowerCase();
          if (statuses.some((s: string) => s.toLowerCase() === normalized)) {
            out.push(row);
          }
        }
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async getThreatById(threatId: number): Promise<ThreatRecord | undefined> {
    const store = wordPressRdbStore.rdb();
    const predicates = new relationalStore.RdbPredicates('threat_model');
    predicates.equalTo('threat_id', threatId);
    const rs = await store.query(predicates);
    try {
      if (!rs.goToNextRow()) {
        return undefined;
      }
      return ScanPersistence.readThreat(rs);
    } finally {
      rs.close();
    }
  }

  async replaceHistoryThreats(localSiteId: number, remoteSiteId: number, threats: ThreatRecord[]): Promise<void> {
    const store = wordPressRdbStore.rdb();
    const del = new relationalStore.RdbPredicates('threat_model');
    del.equalTo('local_site_id', localSiteId);
    del.in('status', ['fixed', 'ignored', 'FIXED', 'IGNORED']);
    await store.delete(del);
    for (let i = 0; i < threats.length; i++) {
      await store.insert('threat_model', ScanPersistence.threatBucket(threats[i]));
    }
  }

  private static readScanState(rs: relationalStore.ResultSet): ScanStateRecord {
    return {
      localSiteId: rs.getLong(rs.getColumnIndex('local_site_id')),
      remoteSiteId: rs.getLong(rs.getColumnIndex('remote_site_id')),
      state: rs.getString(rs.getColumnIndex('scan_state')),
      startDate: rs.getLong(rs.getColumnIndex('start_date')),
      duration: rs.getLong(rs.getColumnIndex('duration')),
      progress: rs.getLong(rs.getColumnIndex('progress')),
      reason: rs.getString(rs.getColumnIndex('reason')),
      error: rs.getString(rs.getColumnIndex('error')),
      initial: rs.getLong(rs.getColumnIndex('initial')) === 1,
      hasCloud: rs.getLong(rs.getColumnIndex('has_cloud')) === 1,
      hasValidCredentials: rs.getLong(rs.getColumnIndex('has_valid_credentials')) === 1
    };
  }

  private static scanStateBucket(state: ScanStateRecord): relationalStore.ValuesBucket {
    return {
      'local_site_id': state.localSiteId,
      'remote_site_id': state.remoteSiteId,
      'scan_state': state.state,
      'start_date': state.startDate,
      'duration': state.duration,
      'progress': state.progress,
      'reason': state.reason,
      'error': state.error,
      'initial': state.initial ? 1 : 0,
      'has_cloud': state.hasCloud ? 1 : 0,
      'has_valid_credentials': state.hasValidCredentials ? 1 : 0
    };
  }

  private static readThreat(rs: relationalStore.ResultSet): ThreatRecord {
    return {
      localId: rs.getLong(rs.getColumnIndex('_id')),
      localSiteId: rs.getLong(rs.getColumnIndex('local_site_id')),
      remoteSiteId: rs.getLong(rs.getColumnIndex('remote_site_id')),
      threatId: rs.getLong(rs.getColumnIndex('threat_id')),
      signature: rs.getString(rs.getColumnIndex('signature')),
      description: rs.getString(rs.getColumnIndex('description')),
      status: rs.getString(rs.getColumnIndex('status')),
      firstDetected: rs.getLong(rs.getColumnIndex('first_detected')),
      fixedOn: rs.getLong(rs.getColumnIndex('fixed_on')),
      fixableFixer: rs.getString(rs.getColumnIndex('fixable_fixer')),
      fixableTarget: rs.getString(rs.getColumnIndex('fixable_target')),
      fileName: rs.getString(rs.getColumnIndex('file_name')),
      diff: rs.getString(rs.getColumnIndex('diff')),
      extension: rs.getString(rs.getColumnIndex('extension')),
      rows: rs.getString(rs.getColumnIndex('rows')),
      context: rs.getString(rs.getColumnIndex('context'))
    };
  }

  private static threatBucket(threat: ThreatRecord): relationalStore.ValuesBucket {
    return {
      'local_site_id': threat.localSiteId,
      'remote_site_id': threat.remoteSiteId,
      'threat_id': threat.threatId,
      'signature': threat.signature,
      'description': threat.description,
      'status': threat.status,
      'first_detected': threat.firstDetected,
      'fixed_on': threat.fixedOn,
      'fixable_fixer': threat.fixableFixer,
      'fixable_target': threat.fixableTarget,
      'file_name': threat.fileName,
      'diff': threat.diff,
      'extension': threat.extension,
      'rows': threat.rows,
      'context': threat.context
    };
  }
}

export const scanPersistence: ScanPersistence = new ScanPersistence();
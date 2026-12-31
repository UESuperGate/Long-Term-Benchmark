export interface ThreatRecord {
  localId: number;
  localSiteId: number;
  remoteSiteId: number;
  threatId: number;
  signature: string;
  description: string;
  status: string;
  firstDetected: number;
  fixedOn: number;
  fixableFixer: string;
  fixableTarget: string;
  fileName: string;
  diff: string;
  extension: string;
  rows: string;
  context: string;
}

export interface ScanStateRecord {
  localSiteId: number;
  remoteSiteId: number;
  state: string;
  startDate: number;
  duration: number;
  progress: number;
  reason: string;
  error: string;
  initial: boolean;
  hasCloud: boolean;
  hasValidCredentials: boolean;
}
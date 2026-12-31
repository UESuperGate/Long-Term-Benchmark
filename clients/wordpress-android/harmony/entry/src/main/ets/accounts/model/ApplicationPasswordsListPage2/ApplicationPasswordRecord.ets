export interface ApplicationPasswordRecord {
  uuid: string;
  name: string;
  createdIso: string;
  lastUsedIso?: string;
  appId?: string;
  lastIp?: string;
}
export interface ApplicationPasswordDetailParams {
  uuid?: string;
  // TODO(data-layer): list cache may pass a snapshot while networking is wired.
  mock_name?: string;
  mock_created_iso?: string;
  mock_last_used_iso?: string;
  mock_last_ip?: string;
}

export interface ApplicationPasswordDetailRecord {
  uuid: string;
  name: string;
  createdIso: string;
  lastUsedIso: string;
  lastIp: string;
}
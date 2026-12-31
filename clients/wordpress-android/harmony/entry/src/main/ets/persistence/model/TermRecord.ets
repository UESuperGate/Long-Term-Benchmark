export interface TermRecord {
  localId: number;
  localSiteId: number;
  remoteId: number;
  taxonomy: string;
  name: string;
  slug: string;
  description: string;
  parent: number;
  hierarchical: boolean;
  count: number;
}
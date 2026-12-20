// Ported from org.wordpress.android.fluxc.model.* + org.wordpress.android.models.*
// + org.wordpress.android.userflags.* + libs/posttypes
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export interface SiteModel {
  localId: number;
  siteId: number;
  name: string;
  url: string;
  xmlRpcUrl: string;
  username: string;
  isWPCom: boolean;
  isJetpackConnected: boolean;
  hasCapabilityEditPosts: boolean;
  hasCapabilityPublishPosts: boolean;
  hasCapabilityManageOptions: boolean;
  softwareVersion: string;
}

export interface AccountModel {
  userId: number;
  username: string;
  displayName: string;
  email: string;
  avatarUrl: string;
  primarySiteId: number;
  accessTokenPresent: boolean;
}

export interface PostTypeModel {
  name: string;
  label: string;
  publiclyQueryable: boolean;
  supportsTitle: boolean;
  supportsEditor: boolean;
  supportsFeaturedImage: boolean;
}

export interface TermModel {
  localId: number;
  remoteTermId: number;
  localSiteId: number;
  taxonomy: string;
  name: string;
  slug: string;
  parentRemoteId: number;
}

export type UserFlagKey =
  | 'jetpack_scan_dismissed'
  | 'quickstart_completed'
  | 'blogging_prompts_enabled'
  | 'feature_tooltip_seen'
  | 'new_stats_enabled';

export interface UserFlagsRecord {
  flags: Record<string, string>;
  updatedAtMs: number;
}

export function createDefaultSiteModel(url: string, xmlRpcUrl: string, name: string = ''): SiteModel {
  return {
    localId: 1,
    siteId: 0,
    name: name.trim() || url,
    url: url.trim(),
    xmlRpcUrl: xmlRpcUrl.trim(),
    username: '',
    isWPCom: false,
    isJetpackConnected: false,
    hasCapabilityEditPosts: true,
    hasCapabilityPublishPosts: true,
    hasCapabilityManageOptions: true,
    softwareVersion: '',
  };
}

export function builtInPostTypes(): PostTypeModel[] {
  return [
    { name: 'post', label: 'Posts', publiclyQueryable: true, supportsTitle: true, supportsEditor: true, supportsFeaturedImage: true },
    { name: 'page', label: 'Pages', publiclyQueryable: true, supportsTitle: true, supportsEditor: true, supportsFeaturedImage: true },
    { name: 'attachment', label: 'Media', publiclyQueryable: true, supportsTitle: true, supportsEditor: false, supportsFeaturedImage: false },
  ];
}

export function defaultAccountModel(username: string): AccountModel {
  return {
    userId: 0,
    username: username.trim(),
    displayName: username.trim(),
    email: '',
    avatarUrl: '',
    primarySiteId: 0,
    accessTokenPresent: false,
  };
}

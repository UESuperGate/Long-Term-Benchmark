export const PUBLICIZE_VISIBLE: string = 'visible';
export const PUBLICIZE_HIDDEN: string = 'hidden';

export const TWITTER_SERVICE_ID: string = 'twitter';
export const FACEBOOK_SERVICE_ID: string = 'facebook';
export const GOOGLE_PLUS_SERVICE_ID: string = 'google_plus';

export type PublicizeConnectAction = 'CONNECT' | 'DISCONNECT' | 'RECONNECT' | 'CONNECT_ANOTHER_ACCOUNT';

export class PublicizeButtonModel {
  id: string = '';
  name: string = '';
  shortName: string = '';
  custom: boolean = false;
  enabled: boolean = false;
  visibility: string = PUBLICIZE_VISIBLE;
  genericon: string = '';

  static fromJson(row: Record<string, Object>): PublicizeButtonModel {
    const m = new PublicizeButtonModel();
    m.id = String(row['ID'] ?? '');
    m.name = String(row['name'] ?? '');
    m.shortName = String(row['shortname'] ?? '');
    m.custom = row['custom'] === true;
    m.enabled = row['enabled'] === true;
    m.visibility = String(row['visibility'] ?? PUBLICIZE_VISIBLE);
    m.genericon = String(row['genericon'] ?? '');
    return m;
  }

  toJson(): Record<string, Object> {
    return {
      'ID': this.id,
      'name': this.name,
      'shortname': this.shortName,
      'custom': this.custom,
      'enabled': this.enabled,
      'visibility': this.visibility,
      'genericon': this.genericon
    };
  }
}

export class PublicizeServiceModel {
  id: string = '';
  label: string = '';
  description: string = '';
  status: string = 'ok';
  connectUrl: string = '';
  iconUrl: string = '';

  static fromJson(row: Record<string, Object>): PublicizeServiceModel {
    const m = new PublicizeServiceModel();
    m.id = String(row['ID'] ?? row['id'] ?? '');
    m.label = String(row['label'] ?? row['name'] ?? '');
    m.description = String(row['description'] ?? '');
    m.status = String(row['status'] ?? 'ok');
    m.connectUrl = String(row['connect_URL'] ?? row['connect_url'] ?? '');
    m.iconUrl = String(row['icon_url'] ?? '');
    return m;
  }
}

export class PublicizeConnectionModel {
  connectionId: number = 0;
  siteId: number = 0;
  userId: number = 0;
  serviceId: string = '';
  externalName: string = '';
  externalProfileUrl: string = '';
  profileImageUrl: string = '';
  status: string = 'ok';
  refreshUrl: string = '';

  getService(): string {
    return this.serviceId;
  }

  static fromJson(row: Record<string, Object>): PublicizeConnectionModel {
    const m = new PublicizeConnectionModel();
    m.connectionId = Number(row['ID'] ?? row['id'] ?? 0);
    m.siteId = Number(row['site_ID'] ?? row['site_id'] ?? 0);
    m.userId = Number(row['user_ID'] ?? row['user_id'] ?? 0);
    m.serviceId = String(row['service'] ?? '');
    m.externalName = String(row['external_name'] ?? '');
    m.externalProfileUrl = String(row['external_profile_URL'] ?? row['external_profile_url'] ?? '');
    m.profileImageUrl = String(row['profile_image_URL'] ?? row['profile_image_url'] ?? '');
    m.status = String(row['status'] ?? 'ok');
    m.refreshUrl = String(row['refresh_URL'] ?? row['refresh_url'] ?? '');
    return m;
  }
}

export class SiteSharingSettingsModel {
  sharingModuleEnabled: boolean = true;
  sharingLabel: string = '';
  sharingButtonStyle: string = 'icon-text';
  allowReblog: boolean = true;
  allowLike: boolean = true;
  allowCommentLikes: boolean = true;
  twitterUsername: string = '';
  isSelfHosted: boolean = false;
}

export class PublicizeListRowModel {
  service: PublicizeServiceModel;
  connectedUsers: string = '';
  isConnected: boolean = false;
  iconAlpha: number = 255;

  constructor(service: PublicizeServiceModel, connectedUsers: string, isConnected: boolean) {
    this.service = service;
    this.connectedUsers = connectedUsers;
    this.isConnected = isConnected;
    this.iconAlpha = isConnected ? 255 : 128;
  }
}
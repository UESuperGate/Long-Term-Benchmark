import { wpComV11RestClient } from '../../connectivity/WpComV11RestClient';
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import {
  PublicizeButtonModel,
  PublicizeConnectionModel,
  PublicizeServiceModel,
  SiteSharingSettingsModel
} from '../model/PublicizeModels';
import { AppLog } from '../../support/logging/AppLog';
import { AppLogTag } from '../../support/logging/AppLogTag';

export class PublicizeApi {
  static async fetchSharingButtons(siteId: number): Promise<PublicizeButtonModel[]> {
    const path = `sites/${siteId}/sharing-buttons`;
    const response = await wpComV11RestClient.getV11(path);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`sharing-buttons GET ${response.statusCode}`);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
  const array = body['sharing_buttons'] as Object[] | undefined;
    if (array === undefined) {
      return [];
    }
    const out: PublicizeButtonModel[] = [];
    for (let i = 0; i < array.length; i++) {
      out.push(PublicizeButtonModel.fromJson(array[i] as Record<string, Object>));
    }
    return out;
  }

  static async saveSharingButtons(siteId: number, buttons: PublicizeButtonModel[]): Promise<PublicizeButtonModel[]> {
    const jsonButtons: Record<string, Object>[] = [];
    for (let i = 0; i < buttons.length; i++) {
      jsonButtons.push(buttons[i].toJson());
    }
    const payload: Record<string, Object> = { 'sharing_buttons': jsonButtons };
    const path = `sites/${siteId}/sharing-buttons`;
    const response = await wpComV11RestClient.postV11(path, payload);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`sharing-buttons POST ${response.statusCode}`);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const key = body['updated'] !== undefined ? 'updated' : 'sharing_buttons';
    const array = body[key] as Object[] | undefined;
    if (array === undefined) {
      AppLog.w(AppLogTag.SUPPORT, 'sharing-buttons POST missing updated array');
      return buttons;
    }
    const out: PublicizeButtonModel[] = [];
    for (let i = 0; i < array.length; i++) {
      out.push(PublicizeButtonModel.fromJson(array[i] as Record<string, Object>));
    }
    return out;
  }

  static async fetchSiteSharingSettings(siteId: number): Promise<SiteSharingSettingsModel> {
    const path = `sites/${siteId}/settings`;
    const response = await wpComV11RestClient.getV11(path);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`site settings GET ${response.statusCode}`);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const settings = body['settings'] as Record<string, Object> | undefined;
    const model = new SiteSharingSettingsModel();
    if (settings !== undefined) {
      model.sharingLabel = String(settings['sharing_label'] ?? '');
      model.sharingButtonStyle = String(settings['sharing_button_style'] ?? 'icon-text');
      model.allowLike = settings['disabled_likes'] !== true;
      model.allowReblog = settings['disabled_reblogs'] !== true;
      model.allowCommentLikes = settings['jetpack_comment_likes_enabled'] === true;
      model.twitterUsername = String(settings['twitter_via'] ?? settings['jetpack-twitter-cards-site-tag'] ?? '');
      model.sharingModuleEnabled = settings['sharing_disabled'] !== true;
    }
    return model;
  }

  static async saveSiteSharingSettings(siteId: number, draft: SiteSharingSettingsModel): Promise<void> {
    const settings: Record<string, Object> = {
      'sharing_label': draft.sharingLabel,
      'sharing_button_style': draft.sharingButtonStyle,
      'disabled_likes': !draft.allowLike,
      'disabled_reblogs': !draft.allowReblog,
      'jetpack_comment_likes_enabled': draft.allowCommentLikes,
      'twitter_via': draft.twitterUsername
    };
    const payload: Record<string, Object> = { 'settings': settings };
    const path = `sites/${siteId}/settings`;
    const response = await wpComV11RestClient.postV11(path, payload);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`site settings POST ${response.statusCode}`);
    }
  }

  static async fetchExternalServices(siteId: number): Promise<PublicizeServiceModel[]> {
    const path = `sites/${siteId}/external-services`;
    const response = await wpComRestClient.getV2(path, { 'type': 'publicize' });
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`external-services GET ${response.statusCode}`);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const array = body['services'] as Object[] | undefined;
    if (array === undefined) {
      return [];
    }
    const out: PublicizeServiceModel[] = [];
    for (let i = 0; i < array.length; i++) {
      out.push(PublicizeServiceModel.fromJson(array[i] as Record<string, Object>));
    }
    return out;
  }

  static async fetchConnections(siteId: number): Promise<PublicizeConnectionModel[]> {
    const path = `sites/${siteId}/publicize-connections`;
    const response = await wpComV11RestClient.getV11(path);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`publicize-connections GET ${response.statusCode}`);
    }
    const body = JSON.parse(response.body) as Record<string, Object>;
    const array = body['connections'] as Object[] | undefined;
    if (array === undefined) {
      return [];
    }
    const out: PublicizeConnectionModel[] = [];
    for (let i = 0; i < array.length; i++) {
      out.push(PublicizeConnectionModel.fromJson(array[i] as Record<string, Object>));
    }
    return out;
  }

  static async disconnectConnection(siteId: number, connectionId: number): Promise<void> {
    const path = `sites/${siteId}/publicize-connections/${connectionId}/delete`;
    const response = await wpComV11RestClient.postV11(path, '');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`disconnect POST ${response.statusCode}`);
    }
  }

  static async fetchKeyringConnections(): Promise<Record<string, Object>> {
    const response = await wpComV11RestClient.getV11('me/keyring-connections');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`keyring-connections GET ${response.statusCode}`);
    }
    return JSON.parse(response.body) as Record<string, Object>;
  }

  static async createConnection(siteId: number, keyringConnectionId: number, externalUserId: string): Promise<PublicizeConnectionModel> {
    const params: Record<string, string> = {
      'keyring_connection_ID': String(keyringConnectionId)
    };
    if (externalUserId.length > 0) {
      params['external_user_ID'] = externalUserId;
    }
    const path = `sites/${siteId}/publicize-connections/new`;
    const response = await wpComV11RestClient.postV11(path, params);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(`connect POST ${response.statusCode}`);
    }
    return PublicizeConnectionModel.fromJson(JSON.parse(response.body) as Record<string, Object>);
  }
}
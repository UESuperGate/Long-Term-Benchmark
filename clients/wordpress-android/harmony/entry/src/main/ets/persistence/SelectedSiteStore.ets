import { appPreferencesStore } from './AppPreferencesStore';

const KEY_SELECTED_SITE_REMOTE_ID: string = 'selected_site_remote_id';
const KEY_SELECTED_SITE_LOCAL_ID: string = 'selected_site_local_id';
const KEY_WP_FOR_TEAMS: string = 'selected_site_wp_for_teams';
const KEY_CURRENT_USER_ID: string = 'current_wpcom_user_id';
const KEY_CAN_REMOVE_USERS: string = 'selected_site_can_remove_users';
const KEY_CAN_PROMOTE_USERS: string = 'selected_site_can_promote_users';

export class SelectedSiteStore {
  static async getRemoteSiteId(): Promise<number> {
    return await appPreferencesStore.getNumber(KEY_SELECTED_SITE_REMOTE_ID, 0);
  }

  static async setRemoteSiteId(siteId: number): Promise<void> {
    await appPreferencesStore.setNumber(KEY_SELECTED_SITE_REMOTE_ID, siteId);
  }

  static async getLocalSiteId(): Promise<number> {
    return await appPreferencesStore.getNumber(KEY_SELECTED_SITE_LOCAL_ID, -1);
  }

  static async setLocalSiteId(localId: number): Promise<void> {
    await appPreferencesStore.setNumber(KEY_SELECTED_SITE_LOCAL_ID, localId);
  }

  static async isWpForTeams(): Promise<boolean> {
    return (await appPreferencesStore.getNumber(KEY_WP_FOR_TEAMS, 0)) === 1;
  }

  static async setWpForTeams(value: boolean): Promise<void> {
    await appPreferencesStore.setNumber(KEY_WP_FOR_TEAMS, value ? 1 : 0);
  }

  static async getCurrentUserId(): Promise<number> {
    return await appPreferencesStore.getNumber(KEY_CURRENT_USER_ID, 0);
  }

  static async setCurrentUserId(userId: number): Promise<void> {
    await appPreferencesStore.setNumber(KEY_CURRENT_USER_ID, userId);
  }

  static async canRemoveUsers(): Promise<boolean> {
    return (await appPreferencesStore.getNumber(KEY_CAN_REMOVE_USERS, 1)) === 1;
  }

  static async canPromoteUsers(): Promise<boolean> {
    return (await appPreferencesStore.getNumber(KEY_CAN_PROMOTE_USERS, 1)) === 1;
  }
}
import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { PeopleTeamRow, wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { decodeHtmlEntities, encodeFormBody } from '../util/TextUtils';

export interface SiteRole {
  name: string;
  displayName: string;
}

export interface InviteValidationItem {
  input: string;
  errorKey?: string;
}

export interface InviteSendResult {
  sent: string[];
  errors: Record<string, string>;
}

export interface InviteLinkStatus {
  role: string;
  expiry: number;
  link: string;
}

const TEAM_PAGE_SIZE: number = 20;

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export interface TeamUsersPageResult {
  users: PeopleTeamRow[];
  found: number;
}

export interface TeamAppendResult {
  users: PeopleTeamRow[];
  end: boolean;
}

export class PeopleApi {
  static async fetchRoles(siteId: number): Promise<SiteRole[]> {
    const response = await wpComRestClient.getV11(`sites/${siteId}/roles/`);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const rolesRaw = json['roles'] as Object[] | undefined;
    const roles: SiteRole[] = [];
    if (rolesRaw !== undefined) {
      for (let i = 0; i < rolesRaw.length; i++) {
        const raw = rolesRaw[i] as Record<string, Object>;
        const role: SiteRole = {
          name: String(raw['name'] ?? ''),
          displayName: decodeHtmlEntities(String(raw['display_name'] ?? raw['name'] ?? ''))
        };
        roles.push(role);
      }
    }
    return roles;
  }

  static async fetchTeamUsers(siteId: number, offset: number): Promise<TeamUsersPageResult> {
    const usersQuery = stringQuery();
    usersQuery.number = String(TEAM_PAGE_SIZE);
    usersQuery.offset = String(offset);
    usersQuery.order_by = 'display_name';
    usersQuery.order = 'ASC';
    const response = await wpComRestClient.getV11(`sites/${siteId}/users`, usersQuery);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const usersRaw = json['users'] as Object[] | undefined;
    const users: PeopleTeamRow[] = [];
    if (usersRaw !== undefined) {
      for (let i = 0; i < usersRaw.length; i++) {
        const raw = usersRaw[i] as Record<string, Object>;
        const roles = raw['roles'] as Object[] | undefined;
        const role = roles !== undefined && roles.length > 0 ? String(roles[0]) : '';
        const user: PeopleTeamRow = {
          personId: String(raw['ID'] ?? ''),
          userName: String(raw['login'] ?? ''),
          displayName: decodeHtmlEntities(String(raw['display_name'] ?? raw['name'] ?? '')),
          avatarUrl: String(raw['avatar_URL'] ?? ''),
          role
        };
        users.push(user);
      }
    }
    const found = Number(json['found'] ?? users.length);
    const result: TeamUsersPageResult = { users: users, found: found };
    return result;
  }

  static async syncTeamFirstPage(localBlogId: number, siteId: number): Promise<PeopleTeamRow[]> {
    const page = await PeopleApi.fetchTeamUsers(siteId, 0);
    await wordPressRdbStore.replaceTeamUsers(localBlogId, page.users);
    return await wordPressRdbStore.listTeamUsers(localBlogId);
  }

  static async appendTeamPage(localBlogId: number, siteId: number, offset: number): Promise<TeamAppendResult> {
    const page = await PeopleApi.fetchTeamUsers(siteId, offset);
    await wordPressRdbStore.upsertTeamUsers(localBlogId, page.users);
    const all = await wordPressRdbStore.listTeamUsers(localBlogId);
    const appendResult: TeamAppendResult = {
      users: all,
      end: offset + page.users.length >= page.found
    };
    return appendResult;
  }

  static async updateUserRole(siteId: number, personId: string, role: string): Promise<PeopleTeamRow | undefined> {
    const fields = stringQuery();
    fields.roles = role;
    const response = await wpComRestClient.postV11(`sites/${siteId}/users/${personId}`, encodeFormBody(fields), undefined);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const roles = json['roles'] as Object[] | undefined;
    const updated: PeopleTeamRow = {
      personId: String(json['ID'] ?? personId),
      userName: String(json['login'] ?? ''),
      displayName: decodeHtmlEntities(String(json['display_name'] ?? '')),
      avatarUrl: String(json['avatar_URL'] ?? ''),
      role: roles !== undefined && roles.length > 0 ? String(roles[0]) : role
    };
    return updated;
  }

  static async removeTeamUser(siteId: number, personId: string): Promise<boolean> {
    const response = await wpComRestClient.postV11(`sites/${siteId}/users/${personId}/delete`, '', undefined);
    const json = JSON.parse(response.body) as Record<string, Object>;
    return json['success'] === true;
  }

  static async validateInvites(siteId: number, users: string[], role: string): Promise<InviteValidationItem[]> {
    const fields = stringQuery();
    fields.role = role;
    for (let i = 0; i < users.length; i++) {
      const key = `invitees[${users[i]}]`;
      fields[key] = users[i];
    }
    const response = await wpComRestClient.postV11(`sites/${siteId}/invites/validate`, encodeFormBody(fields));
    const json = JSON.parse(response.body) as Record<string, Object>;
    const errors = json['errors'] as Record<string, string> | undefined;
    const success = json['success'] as string[] | undefined;
    const results: InviteValidationItem[] = [];
    for (let i = 0; i < users.length; i++) {
      const user = users[i];
      if (errors !== undefined && errors[user] !== undefined) {
        const invalid: InviteValidationItem = { input: user, errorKey: errors[user] };
        results.push(invalid);
      } else if (success !== undefined && success.includes(user)) {
        const okItem: InviteValidationItem = { input: user };
        results.push(okItem);
      } else {
        const unknown: InviteValidationItem = { input: user, errorKey: 'unknown' };
        results.push(unknown);
      }
    }
    return results;
  }

  static async sendInvites(siteId: number, users: string[], role: string, message: string): Promise<InviteSendResult> {
    const fields = stringQuery();
    fields.role = role;
    fields.message = message;
    for (let i = 0; i < users.length; i++) {
      const key = `invitees[${users[i]}]`;
      fields[key] = users[i];
    }
    const response = await wpComRestClient.postV11(`sites/${siteId}/invites/new`, encodeFormBody(fields));
    const json = JSON.parse(response.body) as Record<string, Object>;
    const sentRaw = json['sent'] as string[] | undefined;
    const errorsRaw = json['errors'] as Record<string, string> | undefined;
    const emptyErrors: Record<string, string> = {} as Record<string, string>;
    const inviteResult: InviteSendResult = {
      sent: sentRaw ?? [],
      errors: errorsRaw ?? emptyErrors
    };
    return inviteResult;
  }

  static async fetchInviteLinks(siteId: number): Promise<InviteLinkStatus[]> {
    const response = await wpComRestClient.getV11(`sites/${siteId}/invites`);
    const json = JSON.parse(response.body) as Record<string, Object>;
    const linksRaw = json['links'] as Object[] | undefined;
    const links: InviteLinkStatus[] = [];
    if (linksRaw !== undefined) {
      for (let i = 0; i < linksRaw.length; i++) {
        const raw = linksRaw[i] as Record<string, Object>;
        links.push({
          role: String(raw['role'] ?? ''),
          expiry: Number(raw['expiry'] ?? 0),
          link: String(raw['link'] ?? '')
        });
      }
    }
    return links;
  }

  static async generateInviteLink(siteId: number): Promise<void> {
    await wpComRestClient.postV2(`sites/${siteId}/invites/links/generate`, '');
  }

  static async disableInviteLink(siteId: number): Promise<void> {
    await wpComRestClient.postV2(`sites/${siteId}/invites/links/disable`, '');
  }
}
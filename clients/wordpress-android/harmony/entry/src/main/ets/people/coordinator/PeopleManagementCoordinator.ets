import { SelectedSiteStore } from '../../persistence/SelectedSiteStore';
import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { PeopleTeamRow, wordPressRdbStore } from '../../persistence/WordPressRdbStore';
import { PeopleListPerson } from '../model/PeopleListPage/PeopleListPerson';
import { PersonDetailData, PersonDetailRole } from '../viewmodel/PersonDetailPageViewModel';
import { PeopleApi, SiteRole } from '../data/PeopleApi';

@ObservedV2
export class PeopleManagementCoordinator {
  @Trace active: string = 'PeopleListPage';
  @Trace listState: string = 'loading';
  @Trace people: PeopleListPerson[] = [];
  @Trace loadingMore: boolean = false;
  @Trace canLoadMore: boolean = false;
  @Trace roles: string[] = [];
  @Trace roleLabels: SiteRole[] = [];
  @Trace initialRole: string = '';
  @Trace linksState: string = 'hidden';
  @Trace linksRoles: string[] = [];
  @Trace linksRole: string = '';
  @Trace expiry: string = '';
  @Trace inviteBusy: boolean = false;
  @Trace selectedPerson: PersonDetailData | undefined = undefined;
  private localBlogId: number = -1;
  private remoteSiteId: number = 0;
  private fetchInFlight: boolean = false;
  private teamEnd: boolean = false;

  async bootstrap(): Promise<void> {
    this.localBlogId = await SelectedSiteStore.getLocalSiteId();
    this.remoteSiteId = await SelectedSiteStore.getRemoteSiteId();
    if (this.remoteSiteId <= 0) {
      this.listState = 'error';
      return;
    }
    await this.loadRoles();
    await this.fetchTeam(false);
    if (await SelectedSiteStore.isWpForTeams()) {
      await this.loadInviteLinks();
    } else {
      this.linksState = 'hidden';
    }
  }

  private mapPerson(row: PeopleTeamRow): PeopleListPerson {
    const roleLabel = this.roleLabels.find((r: SiteRole) => r.name === row.role)?.displayName ?? row.role;
    return {
      id: row.personId,
      displayName: row.displayName,
      username: row.userName,
      avatarUrl: row.avatarUrl,
      role: roleLabel,
      subscribedText: ''
    };
  }

  async loadRoles(): Promise<void> {
    try {
      if (!isNetworkAvailable()) {
        return;
      }
      const roles = await PeopleApi.fetchRoles(this.remoteSiteId);
      this.roleLabels = roles;
      this.roles = roles.map((r: SiteRole) => r.displayName);
      if (roles.length > 0) {
        this.initialRole = roles[0].displayName;
      }
    } catch (_e) {
    }
  }

  async fetchTeam(loadMore: boolean): Promise<void> {
    if (this.fetchInFlight || (loadMore && this.teamEnd)) {
      return;
    }
    if (!loadMore) {
      this.listState = 'loading';
    } else {
      this.loadingMore = true;
    }
    if (!isNetworkAvailable()) {
      this.listState = 'offline';
      this.loadingMore = false;
      return;
    }
    this.fetchInFlight = true;
    try {
      if (!loadMore) {
        const rows = await PeopleApi.syncTeamFirstPage(this.localBlogId, this.remoteSiteId);
        this.people = rows.map((row: PeopleTeamRow) => this.mapPerson(row));
        this.teamEnd = rows.length < 20;
      } else {
        const off = await wordPressRdbStore.countTeamUsers(this.localBlogId);
        const page = await PeopleApi.appendTeamPage(this.localBlogId, this.remoteSiteId, off);
        this.people = page.users.map((row: PeopleTeamRow) => this.mapPerson(row));
        this.teamEnd = page.end;
      }
      this.canLoadMore = !this.teamEnd;
      this.listState = this.people.length === 0 ? 'empty' : 'content';
    } catch (_e) {
      this.listState = this.people.length > 0 ? 'content' : 'error';
    } finally {
      this.fetchInFlight = false;
      this.loadingMore = false;
    }
  }

  async openPerson(person: PeopleListPerson): Promise<void> {
    const currentUserId = String(await SelectedSiteStore.getCurrentUserId());
    const canPromote = await SelectedSiteStore.canPromoteUsers();
    const canRemove = await SelectedSiteStore.canRemoveUsers();
    const detail: PersonDetailData = {
      id: person.id,
      displayName: person.displayName,
      username: person.username,
      avatarUrl: person.avatarUrl,
      type: 'USER',
      role: person.role,
      roleLabel: person.role,
      subscribedText: person.subscribedText,
      isCurrentUser: person.id === currentUserId,
      canPromote: canPromote && person.id !== currentUserId,
      canRemove: canRemove && person.id !== currentUserId,
      roles: this.roleLabels.map((r: SiteRole): PersonDetailRole => ({ name: r.name, label: r.displayName }))
    };
    this.selectedPerson = detail;
    this.active = 'PersonDetailPage';
  }

  async changeRole(personId: string, roleDisplayName: string): Promise<void> {
    const role = this.roleLabels.find((r: SiteRole) => r.displayName === roleDisplayName || r.name === roleDisplayName);
    if (role === undefined || !isNetworkAvailable()) {
      return;
    }
    try {
      await PeopleApi.updateUserRole(this.remoteSiteId, personId, role.name);
      await this.fetchTeam(false);
      if (this.selectedPerson !== undefined && this.selectedPerson.id === personId) {
        this.selectedPerson.role = role.displayName;
        this.selectedPerson.roleLabel = role.displayName;
      }
    } catch (_e) {
      await this.fetchTeam(false);
    }
  }

  async removePerson(personId: string): Promise<void> {
    if (!isNetworkAvailable()) {
      return;
    }
    const ok = await PeopleApi.removeTeamUser(this.remoteSiteId, personId);
    if (ok) {
      await wordPressRdbStore.deleteTeamUser(this.localBlogId, personId);
      await this.fetchTeam(false);
      this.active = 'PeopleListPage';
      this.selectedPerson = undefined;
    }
  }

  async sendInvite(users: string[], roleDisplay: string, message: string): Promise<void> {
    this.inviteBusy = true;
    const role = this.roleLabels.find((r: SiteRole) => r.displayName === roleDisplay)?.name ?? roleDisplay;
    try {
      if (!isNetworkAvailable()) {
        return;
      }
      const validation = await PeopleApi.validateInvites(this.remoteSiteId, users, role);
      const valid = validation.filter((v) => v.errorKey === undefined).map((v) => v.input);
      if (valid.length === 0) {
        return;
      }
      await PeopleApi.sendInvites(this.remoteSiteId, valid, role, message);
      await this.fetchTeam(false);
    } finally {
      this.inviteBusy = false;
    }
  }

  async loadInviteLinks(): Promise<void> {
    this.linksState = 'loading';
    try {
      await new Promise<void>((resolve) => setTimeout(resolve, 600));
      if (!isNetworkAvailable()) {
        this.linksState = 'retry';
        return;
      }
      const links = await PeopleApi.fetchInviteLinks(this.remoteSiteId);
      if (links.length === 0) {
        this.linksState = 'generate';
        return;
      }
      this.linksRoles = links.map((l) => l.role);
      this.linksRole = links[0].role;
      this.expiry = links[0].expiry > 0 ? new Date(links[0].expiry * 1000).toLocaleDateString() : '';
      this.linksState = 'available';
    } catch (_e) {
      this.linksState = 'retry';
    }
  }

  async generateLink(): Promise<void> {
    this.inviteBusy = true;
    try {
      await PeopleApi.generateInviteLink(this.remoteSiteId);
      await this.loadInviteLinks();
    } finally {
      this.inviteBusy = false;
    }
  }

  async disableLink(): Promise<void> {
    this.inviteBusy = true;
    try {
      await PeopleApi.disableInviteLink(this.remoteSiteId);
      this.linksState = 'generate';
      this.linksRole = '';
      this.linksRoles = [];
    } finally {
      this.inviteBusy = false;
    }
  }

  switchTab(name: string): void {
    if (name === 'PeopleInvitePage' || name === 'PeopleListPage') {
      this.active = name;
    }
  }

  back(): void {
    if (this.active === 'PeopleInvitePage' || this.active === 'PersonDetailPage') {
      this.active = 'PeopleListPage';
    }
  }
}
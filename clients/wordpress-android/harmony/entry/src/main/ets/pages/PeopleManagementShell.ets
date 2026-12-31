import { PeopleInvitePage } from '../people/PeopleInvitePage';
import { PeopleListPage } from '../people/PeopleListPage';
import { PersonDetailContent } from '../people/PersonDetailPage';
import { PeopleManagementCoordinator } from '../people/coordinator/PeopleManagementCoordinator';
import { PeopleListPerson } from '../people/model/PeopleListPage/PeopleListPerson';
import { common } from '@kit.AbilityKit';

let peopleManagementShellSwitch: ((name: string) => void) | undefined;
export function switchPeopleManagementShell(name: string): void { peopleManagementShellSwitch?.(name); }

@Builder
export function PeopleManagementShellBuilder() {
  PeopleManagementShell()
}

@ComponentV2
export struct PeopleManagementShell {
  @Local coordinator: PeopleManagementCoordinator = new PeopleManagementCoordinator();
  private pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    peopleManagementShellSwitch = (next: string) => this.coordinator.switchTab(next);
    this.coordinator.bootstrap();
  }

  aboutToDisappear(): void {
    peopleManagementShellSwitch = undefined;
  }

  build() {
    NavDestination() {
      Column() {
        if (this.coordinator.active === 'PersonDetailPage' && this.coordinator.selectedPerson !== undefined) {
          PersonDetailContent({
            person: this.coordinator.selectedPerson,
            onBack: () => this.coordinator.back(),
            onRemove: (personId: string) => { this.coordinator.removePerson(personId); },
            onRoleChange: (personId: string, role: string) => { this.coordinator.changeRole(personId, role); }
          })
        } else if (this.coordinator.active === 'PeopleInvitePage') {
          PeopleInvitePage({
            roles: this.coordinator.roles,
            initialRole: this.coordinator.initialRole,
            linksState: this.coordinator.linksState,
            linksRoles: this.coordinator.linksRoles,
            linksRole: this.coordinator.linksRole,
            expiry: this.coordinator.expiry,
            operationInProgress: this.coordinator.inviteBusy,
            onNavigate: (next: string) => this.coordinator.switchTab(next),
            onBack: () => this.coordinator.back(),
            onSend: (users: string[], role: string, message: string) => { this.coordinator.sendInvite(users, role, message); },
            onRoleChanged: (_role: string, _users: string[]) => {},
            onLearnMore: () => {
              const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
              context.startAbility({ action: 'ohos.want.action.viewData', uri: 'https://en.support.wordpress.com/user-roles/' });
            },
            onGenerateLink: () => { this.coordinator.generateLink(); },
            onRetryLink: () => { this.coordinator.loadInviteLinks(); },
            onShareLink: (_role: string) => {},
            onDisableLink: () => { this.coordinator.disableLink(); },
            onLinkRoleChanged: (role: string) => { this.coordinator.linksRole = role; }
          })
        } else {
          PeopleListPage({
            people: this.coordinator.people,
            state: this.coordinator.listState,
            loadingMore: this.coordinator.loadingMore,
            canLoadMore: this.coordinator.canLoadMore,
            onNavigate: (next: string) => this.coordinator.switchTab(next),
            onBack: () => this.pathStack.pop(),
            onPersonSelected: (person: PeopleListPerson) => { this.coordinator.openPerson(person); },
            onFetch: (loadMore: boolean) => { this.coordinator.fetchTeam(loadMore); }
          })
        }
      }
      .layoutWeight(1)
      .width('100%')
      .height('100%')
    }
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const requested: string = String(ctx.pathInfo.param ?? '');
      if (requested) {
        this.coordinator.switchTab(requested);
      } else {
        this.coordinator.active = 'PeopleListPage';
      }
    })
    .hideTitleBar(true)
    .backgroundColor($r('app.color.start_window_background'))
  }
}
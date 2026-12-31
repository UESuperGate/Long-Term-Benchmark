export interface PersonDetailRole {
  name: string
  label: string
}

export interface PersonDetailData {
  id: string
  displayName: string
  username: string
  avatarUrl: string
  type: string
  role: string
  roleLabel: string
  subscribedText: string
  isCurrentUser: boolean
  canPromote: boolean
  canRemove: boolean
  roles: PersonDetailRole[]
}

@ObservedV2
export class PersonDetailPageViewModel {
  @Trace chosenRole: string = ''
  @Trace currentRole: string = ''
  @Trace currentRoleLabel: string = ''

  initialize(person: PersonDetailData): void {
    this.currentRole = person.role
    this.currentRoleLabel = person.roleLabel
    this.chosenRole = person.role
  }

  selectRole(name: string): void { this.chosenRole = name }

  applyRole(roles: PersonDetailRole[]): void {
    this.currentRole = this.chosenRole
    const selected = roles.find((role: PersonDetailRole) => role.name === this.chosenRole)
    this.currentRoleLabel = selected ? selected.label : this.chosenRole
  }
}

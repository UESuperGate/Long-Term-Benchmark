import { ManagePendingAndRequestingMembersPageViewModel } from './viewmodel/ManagePendingAndRequestingMembersPageViewModel'

@Builder
export function ManagePendingAndRequestingMembersPageBuilder() {
  ManagePendingAndRequestingMembersPage()
}

@ComponentV2
export struct ManagePendingAndRequestingMembersPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private model: ManagePendingAndRequestingMembersPageViewModel = new ManagePendingAndRequestingMembersPageViewModel()

  @Builder
  private Requests() {
    Column() {
      Text($r('app.string.RequestingMembersFragment_pending_member_requests')).margin({ left: 16, right: 16, top: 24, bottom: 8 })
      if (this.model.requestsEmpty) {
        Text($r('app.string.RequestingMembersFragment_no_member_requests_to_show')).margin({ left: 16, right: 16, top: 8, bottom: 24 })
      } else {
        Text($r('app.string.RequestingMembersFragment_explanation')).margin({ left: 16, right: 16, top: 8, bottom: 8 })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  private Invites() {
    Column() {
      Text($r('app.string.PendingMembersActivity_people_you_invited')).margin({ left: 16, right: 16, top: 24, bottom: 8 })
      if (this.model.ownInvitesEmpty) {
        Text($r('app.string.PendingMembersActivity_you_have_no_pending_invites')).margin({ left: 16, right: 16, top: 8, bottom: 24 })
      }
      Column() {
        Text($r('app.string.PendingMembersActivity_invites_by_other_group_members')).margin({ left: 16, right: 16, top: 8, bottom: 8 })
        if (this.model.otherInvitesEmpty) {
          Text($r('app.string.PendingMembersActivity_no_pending_invites_by_other_group_members')).margin({ left: 16, right: 16, top: 8, bottom: 8 })
        }
        Text($r('app.string.PendingMembersActivity_missing_detail_explanation')).margin({ left: 16, right: 16, top: 8, bottom: 8 })
      }.width('100%').alignItems(HorizontalAlign.Start).margin({ top: 12 })
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    NavDestination() {
      Column() {
        Tabs({ barPosition: BarPosition.Start }) {
          TabContent() { Scroll() { this.Requests() }.align(Alignment.TopStart) }
            .tabBar($r('app.string.PendingMembersActivity_requests'))
          TabContent() { Scroll() { this.Invites() }.align(Alignment.TopStart) }
            .tabBar($r('app.string.PendingMembersActivity_invites'))
        }.width('100%').layoutWeight(1)
      }.width('100%').height('100%')
    }
    .title($r('app.string.PendingMembersActivity_pending_group_invites'))
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}

@ObservedV2
export class HomeFeedSettingsPageViewModel {
  @Trace destination: string = 'RootPage'

  selectStartDestination(start: string | undefined): string {
    switch (start) {
      case undefined:
      case 'ROOT': this.destination = 'RootPage'; break
      case 'COMMUNITY_MODULES': this.destination = 'CommunityModulePage'; break
      case 'FOR_YOU_MODULES': this.destination = 'ForYouModulePage'; break
      case 'DEFAULT_FEED_VIEW': this.destination = 'DefaultFeedViewPage'; break
      default: throw new Error('Invalid home feed start_destination: ' + start)
    }
    return this.destination
  }
}

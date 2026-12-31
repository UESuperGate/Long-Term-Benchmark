export interface EngagedPerson {
  id: string;
  name: string;
  login: string;
  avatarUrl: string;
  bio: string;
  siteId: number;
  siteTitle: string;
  siteUrl: string;
  blavatarUrl: string;
}

export interface EngagedLikedItem {
  author: string;
  snippet: string;
  avatarUrl: string;
  siteId: number;
  siteUrl: string;
  itemId: number;
  commentPostId: number;
  authorSiteId: number;
  authorSiteUrl: string;
}

@ComponentV2
export struct EngagedPeopleContent {
  @Param header: EngagedLikedItem | undefined = undefined;
  @Param people: EngagedPerson[] = [];
  @Param loading: boolean = false;
  @Param showEmpty: boolean = false;
  @Param emptyTitle: string = '';
  @Param hasMore: boolean = false;
  @Param loadingMore: boolean = false;
  @Event onRetry: () => void = () => {};
  @Event onLoadMore: () => void = () => {};
  @Event onHeader: (header: EngagedLikedItem) => void = () => {};
  @Event onSite: (siteId: number, siteUrl: string) => void = () => {};
  @Local showProfile: boolean = false;
  @Local selected: EngagedPerson | undefined = undefined;

  @Builder
  private profileSheet() {
    Column({ space: 8 }) {
      if (this.selected) {
        Image(this.selected.avatarUrl).width(56).height(56).borderRadius(28)
        Text(this.selected.name)
        if (this.selected.login.length > 0) { Text('@' + this.selected.login) }
        if (this.selected.bio.length > 0) { Text(this.selected.bio) }
        if (this.selected.siteUrl.length > 0) {
          Row({ space: 8 }) {
            Image(this.selected.blavatarUrl).width(40).height(40)
            Column() { Text(this.selected.siteTitle); Text(this.selected.siteUrl) }
              .alignItems(HorizontalAlign.Start)
          }.width('100%').onClick(() => {
            if (this.selected) { this.onSite(this.selected.siteId, this.selected.siteUrl); this.showProfile = false; }
          })
        }
      }
    }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        List() {
          if (this.header) {
            ListItem() {
              Row({ space: 8 }) {
                Image(this.header.avatarUrl).width(32).height(32).borderRadius(16)
                  .onClick(() => {
                    if (this.header) { this.onSite(this.header.authorSiteId, this.header.authorSiteUrl); }
                  })
                Column() { Text(this.header.author).maxLines(1); Text(this.header.snippet).maxLines(1) }
                  .alignItems(HorizontalAlign.Start).layoutWeight(1)
              }.width('100%').padding({ left: 16, right: 16, bottom: 8 })
                .onClick(() => { if (this.header) { this.onHeader(this.header); } })
            }
          }
          ForEach(this.people, (person: EngagedPerson) => {
            ListItem() {
              Row() {
                Image(person.avatarUrl).width(72).height(72).padding(16).borderRadius(36)
                Column({ space: 2 }) {
                  Text(person.name).maxLines(1)
                  if (person.login.length > 0) { Text('@' + person.login).maxLines(1) }
                  Divider()
                }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              }.width('100%').onClick(() => { this.selected = person; this.showProfile = true; })
            }
          }, (person: EngagedPerson) => person.id + ':' + person.name + ':' + person.login + ':' + person.avatarUrl)
          if (this.hasMore) {
            ListItem() {
              if (this.loadingMore) { LoadingProgress().width(32).height(32) }
              else { Button($r('app.string.retry')).onClick(() => this.onLoadMore()) }
            }.onAppear(() => { if (!this.loadingMore) { this.onLoadMore(); } })
          }
        }.width('100%').layoutWeight(1)
        if (this.showEmpty) {
          Column({ space: 16 }) {
            Text(this.emptyTitle)
            Button($r('app.string.retry')).onClick(() => this.onRetry())
          }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        }
      }.width('100%').height('100%')
      if (this.loading) {
        Column({ space: 16 }) { LoadingProgress().width(40).height(40); Text($r('app.string.loading')) }
      }
    }.width('100%').height('100%')
      .bindSheet(this.showProfile, this.profileSheet(), { showClose: false, onDisappear: () => { this.showProfile = false; } })
  }
}

import { ShareIntentReceiverPage2ViewModel, ShareChooserSite } from './viewmodel/ShareIntentReceiverPage2ViewModel';
export { ShareChooserSite } from './viewmodel/ShareIntentReceiverPage2ViewModel';

@ComponentV2
export struct ShareIntentReceiverPage2 {
  @Event onNavigate: (name: string) => void = () => {};
  @Param sites: ShareChooserSite[] = [];
  @Param sharingMedia: boolean = false;
  @Param lastUsedSiteId: number = -1;
  @Event onSelectSite: (siteId: number) => void = (_siteId: number) => {};
  @Event onShare: (action: string, siteId: number) => void = (_action: string, _siteId: number) => {};
  @Local private vm: ShareIntentReceiverPage2ViewModel = new ShareIntentReceiverPage2ViewModel();

  private selectedId(): number {
    return this.vm.selectedId(this.sites, this.lastUsedSiteId);
  }

  build() {
    Column() {
      List() {
        ListItem() {
          Text(this.sites.length === 1 ? $r('app.string.share_intent_adding_to') : $r('app.string.share_intent_pick_site'))
            .width('100%').fontSize(12).fontColor($r('app.color.colorPrimary'))
            .padding({ left: 16, right: 16, top: 16 })
        }
        ForEach(this.sites, (site: ShareChooserSite) => {
          ListItem() {
            Row() {
              Image(site.iconUrl ? site.iconUrl : $r('app.media.bg_rectangle_placeholder_radius_4dp_globe_32dp'))
                .width(40).height(40).borderRadius(5).margin({ right: 16 })
              Column() {
                Text(site.name).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(16)
                Text(site.domain).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).fontSize(14)
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
              Radio({ value: site.localId.toString(), group: 'share_site' })
                .checked(this.selectedId() === site.localId)
                .hitTestBehavior(HitTestMode.None).margin({ left: 6, right: 6 })
            }
            .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .onClick(() => {
              this.vm.select(site.localId);
              this.onSelectSite(site.localId);
            })
          }
        }, (site: ShareChooserSite) => `${site.localId}-${site.name}-${site.domain}-${site.iconUrl}-${this.selectedId()}`)
      }.layoutWeight(1).width('100%')
      Column() {
        if (this.sharingMedia) {
          Button($r('app.string.share_action_media')).width('100%').margin({ bottom: 4 })
            .enabled(this.sites.length > 0).onClick(() => this.onShare('media_library', this.selectedId()))
        }
        Button($r('app.string.share_action_post')).width('100%').enabled(this.sites.length > 0)
          .onClick(() => this.onShare('new_post', this.selectedId()))
      }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
  }
}
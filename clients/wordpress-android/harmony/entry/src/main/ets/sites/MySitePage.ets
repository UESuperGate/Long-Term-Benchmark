import { MySitePageViewModel } from './viewmodel/MySitePageViewModel';

@ComponentV2
export struct MySitePage {
  @Event onNavigate: (name: string) => void = () => {};
  @Event onRemindJetpackLater: () => void = () => {};
  @Event onHideJetpackCard: () => void = () => {};
  @Event onRefresh: () => void = () => {};
  @Param hasSite: boolean = false;
  @Param siteTitle: string = '';
  @Param siteUrl: string = '';
  @Param accountName: string = '';
  @Param accountAvatar: string = '';
  @Param canEditPages: boolean = false;
  @Param isSelfHostedAdmin: boolean = false;
  @Param experimentalPostTypes: boolean = false;
  @Param canManageOptions: boolean = false;
  @Param accessedViaWpComRest: boolean = true;
  @Param canEditThemeOptions: boolean = false;
  @Param hasApplicationPassword: boolean = false;
  @Param selfHostedRest: boolean = false;
  @Param showWpAdmin: boolean = false;
  @Param showJetpackFeature: boolean = false;
  @Local private model: MySitePageViewModel = new MySitePageViewModel();
  @Local private refreshing: boolean = false;

  @Builder
  private siteItem(title: Resource, icon: Resource, route: string) {
    Row({ space: 24 }) {
      Image(icon).width(24).height(24).fillColor($r('app.color.black'))
      Text(title).fontSize(16).layoutWeight(1)
      Image($r('app.media.ic_chevron_right_white_24dp')).width(24).height(24).fillColor($r('app.color.black'))
    }
    .width('100%').height(56).padding({ left: 16, right: 16 })
    .onClick(() => this.onNavigate(route))
  }

  @Builder
  private category(title: Resource) {
    Text(title).fontSize(14).fontWeight(FontWeight.Medium)
      .width('100%').padding({ left: 16, right: 16, top: 24, bottom: 8 })
  }

  @Builder
  private noSites() {
    Column() {
      Column({ space: 16 }) {
        Image($r('app.media.img_illustration_site_wordpress_camera_pencils_226dp'))
          .width(226).height(226).objectFit(ImageFit.Contain)
        Text($r('app.string.my_site_create_new_site_title')).fontSize(20).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
        Text($r('app.string.my_site_create_new_site')).fontSize(14).textAlign(TextAlign.Center)
        Button($r('app.string.my_site_add_new_site')).onClick(() => this.onNavigate('LoginShell'))
      }
      .layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
      .padding({ left: 24, right: 24, top: 56 })
      if (this.accountName.length > 0 || this.accountAvatar.length > 0) {
        Row({ space: 16 }) {
          Image(this.accountAvatar.length > 0 ? this.accountAvatar : $r('app.media.ic_user_primary_white_24'))
            .width(40).height(40).borderRadius(20)
          Column() {
            if (this.accountName.length > 0) { Text(this.accountName).fontSize(20).maxLines(1) }
            Text($r('app.string.account_and_settings')).fontSize(14)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        }.width('100%').padding(16).onClick(() => this.onNavigate('MePage2'))
      }
    }.width('100%').height('100%')
  }

  @Builder
  private siteContent() {
    Column() {
      Row({ space: 16 }) {
        Image($r('app.media.ic_wordpress_white_24dp')).width(40).height(40).fillColor($r('app.color.primary'))
        Column({ space: 4 }) {
          Text(this.siteTitle).fontSize(18).fontWeight(FontWeight.Medium).maxLines(1)
          Text(this.siteUrl).fontSize(14).maxLines(1)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      }.width('100%').padding(16).onClick(() => this.onNavigate('ChooseSitePage'))
      if (this.showJetpackFeature && !this.model.jetpackCardDismissed) {
        Column({ space: 12 }) {
          Text($r('app.string.jetpack_feature_card_content_phase_self_hosted_and_new_users')).fontSize(14)
          Row() {
            Button($r('app.string.jetpack_feature_card_menu_item_remind_me_later'))
              .onClick(() => { this.model.remindLater(); this.onRemindJetpackLater(); })
            Button($r('app.string.my_site_dashboard_card_more_menu_hide_card'))
              .onClick(() => { this.model.hideCard(); this.onHideJetpackCard(); })
          }.width('100%')
        }.width('100%').padding(16)
      }
      this.category($r('app.string.my_site_header_content'))
      this.siteItem($r('app.string.my_site_btn_blog_posts'), $r('app.media.ic_posts_white_24dp'), 'PostsListPage')
      if (this.isSelfHostedAdmin || this.canEditPages) {
        this.siteItem($r('app.string.my_site_btn_site_pages'), $r('app.media.ic_pages_white_24dp'), 'PagesPage')
      }
      if (this.experimentalPostTypes) {
        this.siteItem($r('app.string.post_types_screen_title'), $r('app.media.ic_posts_white_24dp'), 'CptPostTypesPage')
      }
      this.siteItem($r('app.string.media'), $r('app.media.ic_media_white_24dp'), 'MediaBrowserPage')
      this.siteItem($r('app.string.my_site_btn_comments'), $r('app.media.ic_comment_white_24dp'), 'UnifiedCommentsPage')
      this.category($r('app.string.my_site_header_manage'))
      if (this.hasApplicationPassword && this.canEditThemeOptions) {
        this.siteItem($r('app.string.menus'), $r('app.media.ic_gridicons_menus'), 'NavMenusPage')
      }
      this.siteItem($r('app.string.me'), $r('app.media.ic_user_primary_white_24'), 'MePage2')
      if (this.canManageOptions || !this.accessedViaWpComRest) {
        this.siteItem($r('app.string.my_site_btn_site_settings'), $r('app.media.ic_cog_white_24dp'), 'BlogPreferencesPage')
      }
      if (this.selfHostedRest) {
        this.siteItem($r('app.string.application_password_info_title'), $r('app.media.ic_outline_key_vertical_24'), 'ApplicationPasswordsListPage')
      }
      if (this.showWpAdmin) {
        this.siteItem($r('app.string.my_site_btn_wp_admin'), $r('app.media.ic_wordpress_white_24dp'), 'WPWebViewPage')
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Refresh({ refreshing: this.refreshing }) {
        if (this.hasSite) {
          Scroll() { this.siteContent() }.width('100%').height('100%').align(Alignment.TopStart)
        } else {
          this.noSites()
        }
      }
      .width('100%').layoutWeight(1).backgroundColor($r('app.color.white'))
      .onRefreshing(async () => {
        this.refreshing = true;
        this.onRefresh();
        this.refreshing = false;
      })
    }.width('100%').height('100%')
  }
}
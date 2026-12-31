export class SiteMenuItem {
  key: string;
  title: ResourceStr;
  icon: Resource | undefined;
  route: string;

  constructor(key: string, title: ResourceStr, icon: Resource | undefined, route: string) {
    this.key = key;
    this.title = title;
    this.icon = icon;
    this.route = route;
  }
}

import { SelectedSiteRepository } from '../SelectedSiteRepository';

@ObservedV2
export class MenuPageViewModel {
  @Trace items: SiteMenuItem[] = [
    new SiteMenuItem('content', $r('app.string.my_site_header_content'), undefined, ''),
    new SiteMenuItem('posts', $r('app.string.my_site_btn_blog_posts'), $r('app.media.ic_posts_white_24dp'), 'PostsListPage'),
    new SiteMenuItem('media', $r('app.string.media'), $r('app.media.ic_media_white_24dp'), 'MediaBrowserPage'),
    new SiteMenuItem('comments', $r('app.string.my_site_btn_comments'), $r('app.media.ic_comment_white_24dp'), 'UnifiedCommentsPage'),
    new SiteMenuItem('traffic', $r('app.string.my_site_header_traffic'), undefined, ''),
    new SiteMenuItem('stats', $r('app.string.stats'), $r('app.media.ic_stats_alt_white_24dp'), 'StatsPage'),
    new SiteMenuItem('manage', $r('app.string.my_site_header_manage'), undefined, ''),
    new SiteMenuItem('themes', $r('app.string.themes'), $r('app.media.ic_wordpress_white_24dp'), 'ThemeBrowserPage'),
    new SiteMenuItem('plugins', $r('app.string.my_site_btn_plugins'), $r('app.media.ic_wordpress_white_24dp'), 'PluginBrowserPage'),
    new SiteMenuItem('subscribers', $r('app.string.subscribers'), $r('app.media.ic_wordpress_white_24dp'), 'SubscribersPage'),
    new SiteMenuItem('domains', $r('app.string.domains'), $r('app.media.ic_wordpress_white_24dp'), 'DomainsDashboardPage'),
    new SiteMenuItem('activity', $r('app.string.activity_log'), $r('app.media.ic_wordpress_white_24dp'), 'ActivityLogListPage'),
    new SiteMenuItem('scan', $r('app.string.scan'), $r('app.media.ic_wordpress_white_24dp'), 'ScanPage'),
    new SiteMenuItem('publicize', $r('app.string.publicize_button'), $r('app.media.ic_wordpress_white_24dp'), 'PublicizeListPage'),
    new SiteMenuItem('rs_posts', $r('app.string.posts'), $r('app.media.ic_posts_white_24dp'), 'PostRsListPage'),
    new SiteMenuItem('rs_pages', $r('app.string.pages'), $r('app.media.ic_pages_white_24dp'), 'PagesRsListPage'),
    new SiteMenuItem('rs_comments', $r('app.string.comments'), $r('app.media.ic_comment_white_24dp'), 'CommentsRsListPage'),
    new SiteMenuItem('me_legacy', $r('app.string.me'), $r('app.media.ic_user_primary_white_24'), 'MePage'),
    new SiteMenuItem('site_monitor', $r('app.string.site_monitoring'), $r('app.media.ic_wordpress_white_24dp'), 'SiteMonitorParentPage')
  ];

  rebuild(): void {
    const all = [
      new SiteMenuItem('content', $r('app.string.my_site_header_content'), undefined, ''),
      new SiteMenuItem('posts', $r('app.string.my_site_btn_blog_posts'), $r('app.media.ic_posts_white_24dp'), 'PostsListPage'),
      new SiteMenuItem('media', $r('app.string.media'), $r('app.media.ic_media_white_24dp'), 'MediaBrowserPage'),
      new SiteMenuItem('comments', $r('app.string.my_site_btn_comments'), $r('app.media.ic_comment_white_24dp'), 'UnifiedCommentsPage'),
      new SiteMenuItem('traffic', $r('app.string.my_site_header_traffic'), undefined, ''),
      new SiteMenuItem('stats', $r('app.string.stats'), $r('app.media.ic_stats_alt_white_24dp'), 'StatsPage'),
      new SiteMenuItem('manage', $r('app.string.my_site_header_manage'), undefined, ''),
      new SiteMenuItem('themes', $r('app.string.themes'), $r('app.media.ic_wordpress_white_24dp'), 'ThemeBrowserPage'),
      new SiteMenuItem('plugins', $r('app.string.my_site_btn_plugins'), $r('app.media.ic_wordpress_white_24dp'), 'PluginBrowserPage'),
      new SiteMenuItem('subscribers', $r('app.string.subscribers'), $r('app.media.ic_wordpress_white_24dp'), 'SubscribersPage'),
      new SiteMenuItem('domains', $r('app.string.domains'), $r('app.media.ic_wordpress_white_24dp'), 'DomainsDashboardPage'),
      new SiteMenuItem('activity', $r('app.string.activity_log'), $r('app.media.ic_wordpress_white_24dp'), 'ActivityLogListPage'),
      new SiteMenuItem('scan', $r('app.string.scan'), $r('app.media.ic_wordpress_white_24dp'), 'ScanPage'),
      new SiteMenuItem('publicize', $r('app.string.publicize_button'), $r('app.media.ic_wordpress_white_24dp'), 'PublicizeListPage'),
      new SiteMenuItem('rs_posts', $r('app.string.posts'), $r('app.media.ic_posts_white_24dp'), 'PostRsListPage'),
      new SiteMenuItem('rs_pages', $r('app.string.pages'), $r('app.media.ic_pages_white_24dp'), 'PagesRsListPage'),
      new SiteMenuItem('rs_comments', $r('app.string.comments'), $r('app.media.ic_comment_white_24dp'), 'CommentsRsListPage'),
      new SiteMenuItem('me_legacy', $r('app.string.me'), $r('app.media.ic_user_primary_white_24'), 'MePage'),
      new SiteMenuItem('site_monitor', $r('app.string.site_monitoring'), $r('app.media.ic_wordpress_white_24dp'), 'SiteMonitorParentPage')
    ];
    const site = SelectedSiteRepository.getSelectedSite();
    const hideAllDomains = site?.isWpCom === true;
    this.items = all.filter((item: SiteMenuItem) => !(hideAllDomains && item.key === 'domains'));
  }
}

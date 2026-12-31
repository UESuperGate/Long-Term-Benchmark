import { PluginBrowserPageViewModel } from './viewmodel/PluginBrowserPageViewModel';
import { PluginDirectoryType, PluginListItemModel, PluginListRouteType } from './model/PluginRecords';
import { pluginStoreService, PluginBucketState } from './service/PluginStoreService';
import { PluginRow } from './components/PluginRow';
import { SiteContextStore } from '../persistence/SiteContextStore';
import { promptAction } from '@kit.ArkUI';
import { PluginDetailRouteParams, PluginListRouteParams } from '../navigation/CommonRouteParams';

@Builder
export function PluginBrowserPageBuilder() {
  PluginBrowserPage()
}

@ComponentV2
export struct PluginBrowserPage {
  @Local private model: PluginBrowserPageViewModel = new PluginBrowserPageViewModel();
  @Local private hideSearchPanel: boolean = true;
  private pathStack: NavPathStack = new NavPathStack();

  @Builder
  private section(title: ResourceStr, bucket: PluginBucketState, listType: PluginListRouteType) {
    if (bucket.items.length > 0 || bucket.loading) {
      Column() {
        Row() {
          Text(title).fontSize(16).fontWeight(FontWeight.Medium).layoutWeight(1)
          Button($r('app.string.plugin_see_all')).fontSize(14).onClick(() => {
            this.model.title = title;
            const listParams: PluginListRouteParams = { list_type: listType };
            this.pathStack.pushPathByName('PluginListPage', listParams);
          })
        }.width('100%').padding({ left: 12, right: 12, top: 8 })
        Scroll() {
          Row() {
            // FOREACH-KEY: plugin slug stable per store row
            ForEach(bucket.items.slice(0, 6), (item: PluginListItemModel) => {
              Column() {
                PluginRow({
                  item: item,
                  onSelect: () => {
                    this.model.title = $r('app.string.my_site_btn_plugins');
                    const detailParams: PluginDetailRouteParams = {
                      slug: item.slug,
                      plugin_name: item.pluginName
                    };
                    this.pathStack.pushPathByName('PluginDetailPage', detailParams);
                  }
                })
              }.width(280)
            }, (item: PluginListItemModel) => item.slug)
          }
        }.scrollable(ScrollDirection.Horizontal).width('100%')
      }.opacity(bucket.loading && bucket.items.length === 0 ? 0.5 : 1)
      .animation({ duration: 200, curve: Curve.EaseInOut })
    }
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('←').onClick(() => {
            if (this.model.searching) {
              this.model.searching = false;
              pluginStoreService.clearSearch();
              this.hideSearchPanel = true;
            } else {
              this.pathStack.pop();
            }
          })
          if (this.model.searching) {
            TextInput({ placeholder: $r('app.string.search'), text: this.model.searchQuery })
              .layoutWeight(1)
              .onChange((value: string) => {
                this.model.searchQuery = value;
                pluginStoreService.scheduleSearch(value);
              })
              .onSubmit(() => {
                this.model.searchQuery = pluginStoreService.searchQuery;
              })
          } else {
            Text(this.model.title).layoutWeight(1).fontSize(18)
          }
          if (!this.model.searching) {
            Button($r('app.string.search')).onClick(() => {
              this.model.searching = true;
              this.hideSearchPanel = false;
            })
            Button($r('app.string.plugin_manage')).onClick(() => {
              const siteListParams: PluginListRouteParams = { list_type: PluginListRouteType.SITE };
              this.pathStack.pushPathByName('PluginListPage', siteListParams);
            })
          }
        }.width('100%').padding(8)

        if (this.model.searching && !this.hideSearchPanel) {
          Column() {
            if (pluginStoreService.search.loading) {
              LoadingProgress().width(32).height(32).margin(16)
            }
            List() {
              // FOREACH-KEY: search result identity keyed by slug
              ForEach(pluginStoreService.search.items, (item: PluginListItemModel) => {
                ListItem() {
                  PluginRow({
                    item: item,
                    onSelect: () => {
                      this.model.searching = false;
                      pluginStoreService.clearSearch();
                      const searchDetail: PluginDetailRouteParams = {
                        slug: item.slug,
                        plugin_name: item.pluginName
                      };
                      this.pathStack.pushPathByName('PluginDetailPage', searchDetail);
                    }
                  })
                }
              }, (item: PluginListItemModel) => item.slug)
            }.layoutWeight(1)
            if (this.model.searchQuery.length >= 2 && !pluginStoreService.search.loading &&
              pluginStoreService.search.items.length === 0) {
              Text($r('app.string.plugin_empty_text')).padding(16)
            }
          }.layoutWeight(1).width('100%')
        } else {
          Scroll() {
            Column() {
              if (pluginStoreService.sitePlugins.loading && pluginStoreService.featured.loading &&
                pluginStoreService.popular.loading && pluginStoreService.recent.loading &&
                pluginStoreService.sitePlugins.items.length === 0) {
                LoadingProgress().width(48).height(48).margin(24)
              }
              this.section($r('app.string.plugin_caption_installed'), pluginStoreService.sitePlugins,
                PluginListRouteType.SITE)
              this.section($r('app.string.plugin_caption_featured'), pluginStoreService.featured,
                PluginListRouteType.FEATURED)
              this.section($r('app.string.plugin_caption_popular'), pluginStoreService.popular,
                PluginListRouteType.POPULAR)
              this.section($r('app.string.plugin_caption_new'), pluginStoreService.recent, PluginListRouteType.NEW)
            }.width('100%')
          }.layoutWeight(1)
        }

        if (pluginStoreService.featured.error.length > 0 && pluginStoreService.featured.items.length === 0) {
          Text($r('app.string.plugin_fetch_error')).padding(8)
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady(async (context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const site = SiteContextStore.getActiveSite();
      if (site === undefined) {
        this.model.showSiteMissing = true;
        promptAction.showToast({ message: $r('app.string.plugin_check_domain_credit_error') });
        this.pathStack.pop();
        return;
      }
      await pluginStoreService.start(site);
    })
    .onShown(() => {
      this.model.title = $r('app.string.my_site_btn_plugins');
    })
  }
}
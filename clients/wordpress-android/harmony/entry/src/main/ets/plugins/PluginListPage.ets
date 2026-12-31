import { PluginDetailRouteParams } from '../navigation/CommonRouteParams';
import { PluginListPageViewModel } from './viewmodel/PluginListPageViewModel';
import { PluginDirectoryType, PluginListItemModel, PluginListRouteType } from './model/PluginRecords';
import { pluginStoreService, PluginBucketState } from './service/PluginStoreService';
import { PluginRow } from './components/PluginRow';
import { connection } from '@kit.NetworkKit';
import { promptAction } from '@kit.ArkUI';

export interface PluginListPageArgs {
  list_type?: string;
  search_query?: string;
}

function isOnline(): boolean {
  try {
    return connection.getNetCapabilitiesSync(connection.getDefaultNetSync()) !== undefined;
  } catch (_e) {
    return true;
  }
}

@Builder
export function PluginListPageBuilder() {
  PluginListPage()
}

@ComponentV2
export struct PluginListPage {
  @Local private model: PluginListPageViewModel = new PluginListPageViewModel();
  @Local private refreshing: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();

  private bucket(): PluginBucketState {
    if (this.model.listType === PluginListRouteType.SEARCH) {
      return pluginStoreService.search;
    }
    const dir = pluginStoreService.routeToDirectory(this.model.listType);
    return pluginStoreService.bucketForType(dir);
  }

  private titleForType(): ResourceStr {
    switch (this.model.listType) {
      case PluginListRouteType.SITE:
        return $r('app.string.plugin_caption_installed');
      case PluginListRouteType.FEATURED:
        return $r('app.string.plugin_caption_featured');
      case PluginListRouteType.POPULAR:
        return $r('app.string.plugin_caption_popular');
      case PluginListRouteType.NEW:
        return $r('app.string.plugin_caption_new');
      default:
        return $r('app.string.plugin_caption_search');
    }
  }

  private async refresh(): Promise<void> {
    if (!isOnline()) {
      this.refreshing = false;
      promptAction.showToast({ message: $r('app.string.no_network_message') });
      return;
    }
    if (this.model.listType === PluginListRouteType.SEARCH) {
      await pluginStoreService.executeSearch(this.model.searchQuery);
    } else {
      const dir = pluginStoreService.routeToDirectory(this.model.listType);
      await pluginStoreService.fetchDirectory(dir, false);
    }
    this.refreshing = false;
  }

  private async loadMore(): Promise<void> {
    if (this.model.listType === PluginListRouteType.SEARCH) {
      return;
    }
    const dir = pluginStoreService.routeToDirectory(this.model.listType);
    await pluginStoreService.fetchDirectory(dir, true);
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('←').onClick(() => this.pathStack.pop())
          Text(this.titleForType()).layoutWeight(1).fontSize(18)
        }.width('100%').padding(8)

        Refresh({ refreshing: $$this.refreshing }) {
          List() {
            ForEach(this.bucket().items, (item: PluginListItemModel) => {
              ListItem() {
                PluginRow({
                  item: item,
                  onSelect: () => {
                    const detailParams: PluginDetailRouteParams = {
                      slug: item.slug,
                      plugin_name: item.pluginName
                    };
                    this.pathStack.pushPathByName('PluginDetailPage', detailParams);
                  }
                })
              }
            }, (item: PluginListItemModel) => `${item.slug}_${item.installedVersion}_${item.isActive}`)

            if (this.bucket().loadingMore) {
              ListItem() {
                LoadingProgress().width(32).height(32).margin(16)
              }
            }
          }
          .onReachEnd(() => {
            if (this.bucket().canLoadMore && !this.bucket().loadingMore) {
              this.loadMore();
            }
          })
          .layoutWeight(1)
        }
        .onRefreshing(() => {
          this.refreshing = true;
          this.refresh();
        })
        .layoutWeight(1)

        if (this.bucket().loading && this.bucket().items.length === 0) {
          LoadingProgress().width(48).height(48)
        }
        if (this.model.listType === PluginListRouteType.SEARCH && this.model.searchQuery.length >= 2 &&
          !this.bucket().loading && this.bucket().items.length === 0) {
          Text($r('app.string.plugin_empty_text')).padding(16)
        }
        if (this.bucket().error.length > 0 && this.bucket().items.length === 0) {
          Text(this.model.listType === PluginListRouteType.SEARCH ?
            $r('app.string.plugin_search_error') : $r('app.string.plugin_fetch_error')).padding(16)
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady(async (context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const args = context.pathInfo.param as PluginListPageArgs;
      if (args?.list_type !== undefined) {
        this.model.listType = args.list_type as PluginListRouteType;
      }
      if (args?.search_query !== undefined) {
        this.model.searchQuery = args.search_query;
        this.model.listType = PluginListRouteType.SEARCH;
        await pluginStoreService.executeSearch(this.model.searchQuery);
      } else {
        const dir = pluginStoreService.routeToDirectory(this.model.listType);
        if (!pluginStoreService.bucketForType(dir).ready) {
          await pluginStoreService.fetchDirectory(dir, false);
        }
      }
    })
  }
}
import { PluginListRouteType } from '../model/PluginRecords';

@ObservedV2
export class PluginListPageViewModel {
  @Trace listType: PluginListRouteType = PluginListRouteType.POPULAR;
  @Trace searchQuery: string = '';
}
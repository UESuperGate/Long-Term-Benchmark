@ObservedV2
export class PluginBrowserPageViewModel {
  @Trace title: ResourceStr = $r('app.string.my_site_btn_plugins');
  @Trace searching: boolean = false;
  @Trace searchQuery: string = '';
  @Trace showSiteMissing: boolean = false;
}
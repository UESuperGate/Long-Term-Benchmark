import { PostStatsDetailPageViewModel, PostStatsParams } from '../../posts/viewmodel/PostStatsDetailPageViewModel';

export interface StatsDetailRouteParams extends PostStatsParams {
  site_id?: number;
}

@ObservedV2
export class StatsDetailPageViewModel {
  @Trace shellTitle: string = '';
  readonly postVm: PostStatsDetailPageViewModel = new PostStatsDetailPageViewModel();

  initializeShell(params?: StatsDetailRouteParams): void {
    this.shellTitle = params?.post_title ?? '';
    this.postVm.initialize(params);
  }
}
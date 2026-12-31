@ObservedV2
export class ReaderTag {
  tag_slug: string = '';
  tag_type: number = 0;
  tag_display_name: string = '';
  tag_title: string = '';
  endpoint: string = '';
  @Trace is_following: boolean = false;
  @Trace followRequestRunning: boolean = false;
}
@ObservedV2
export class LayoutListItem {
  @Trace slug: string = '';
  @Trace title: string = '';
  @Trace selected: boolean = false;
}

@ObservedV2
export class LayoutCategoryUi {
  @Trace slug: string = '';
  @Trace title: string = '';
  @Trace description: string = '';
  @Trace isRecommended: boolean = false;
  @Trace layouts: LayoutListItem[] = [];
}
import { common } from '@kit.AbilityKit';
import { MainTopAppBar } from '../pages/components/DebugSharedPreferenceFlagsPage/MainTopAppBar';
import { DetailTag, DetailTagGroup, TagsDetailParams, TagsAndCategoriesDetailPageViewModel } from './viewmodel/TagsAndCategoriesDetailPageViewModel';

@Builder
export function TagsAndCategoriesDetailPageBuilder() { TagsAndCategoriesDetailPage() }

@ComponentV2
export struct TagsAndCategoriesDetailPage {
  @Local private viewModel: TagsAndCategoriesDetailPageViewModel = new TagsAndCategoriesDetailPageViewModel();
  @Local private expanded: number[] = [];
  private pathStack: NavPathStack = new NavPathStack();

  private toggle(index: number): void {
    if (this.expanded.includes(index)) this.expanded = this.expanded.filter((item: number) => item !== index);
    else this.expanded = [...this.expanded, index];
  }
  private async openUrl(url: string): Promise<void> {
    if (url.length === 0) {
      return;
    }
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      await ctx.openLink(url);
    } catch (_e) {
      // ignore
    }
  }
  @Builder private listHeader() {
    Row() {
      Text($r('app.string.stats_insights_tags_and_categories')).layoutWeight(1)
      Text($r('app.string.stats_views'))
    }.width('100%').padding({ bottom: 8 })
  }
  build() {
    NavDestination() {
      Column() {
        MainTopAppBar({ title: $r('app.string.stats_insights_tags_and_categories'), onNavigationIconClick: () => this.pathStack.pop() })
        if (this.viewModel.state === 'loading') {
          Column() {
            this.listHeader()
            ForEach([0, 1, 2, 3, 4, 5, 6, 7, 8, 9], () => {
              Row().width('100%').height(20).margin({ top: 12 }).backgroundColor($r('app.color.colorPrimary')).opacity(0.12)
            })
          }.width('100%').padding({ left: 16, right: 16, top: 16 })
        } else if (this.viewModel.state === 'error') {
          Column({ space: 16 }) {
            if (this.viewModel.errorMessage.length > 0) { Text(this.viewModel.errorMessage) }
            else { Text($r('app.string.stats_error_api')) }
            Button($r('app.string.retry')).onClick(() => void this.viewModel.retry())
          }.width('100%').layoutWeight(1).padding(16).justifyContent(FlexAlign.Center)
        } else if (this.viewModel.state === 'empty' || this.viewModel.items.length === 0) {
          Column() {
            Text($r('app.string.stats_insights_tags_empty')).textAlign(TextAlign.Center)
          }.width('100%').layoutWeight(1).padding(16).justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column({ space: 4 }) {
              this.listHeader()
              ForEach(this.viewModel.items, (group: DetailTagGroup, index: number) => {
                Column({ space: 4 }) {
                  Stack({ alignContent: Alignment.Start }) {
                    Row().width(`${this.viewModel.barWidth(group.views)}%`).height(48)
                      .backgroundColor($r('app.color.colorPrimary')).opacity(0.08).hitTestBehavior(HitTestMode.None)
                    Row() {
                      Text((index + 1).toString()).width(32)
                      if (group.tags.length > 1) { Text(this.expanded.includes(index) ? '⌃' : '⌄').margin({ right: 4 }) }
                      Text(group.name).layoutWeight(1).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(group.viewsText).fontWeight(FontWeight.Bold).margin({ left: 16 })
                    }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 }).onClick(() => {
                      if (group.tags.length > 1) this.toggle(index);
                      else if (group.link) this.openUrl(group.link);
                    })
                  }.width('100%')
                  if (this.expanded.includes(index) && group.tags.length > 1) {
                    Column({ space: 2 }) {
                      ForEach(group.tags, (tag: DetailTag) => {
                        Row({ space: 8 }) {
                          Row().width(2).height(24).backgroundColor($r('app.color.colorPrimary')).opacity(0.3).hitTestBehavior(HitTestMode.None)
                          Text(tag.name).layoutWeight(1)
                        }.width('100%').padding({ top: 4, bottom: 4 }).onClick(() => {
                          if (tag.link) this.openUrl(tag.link);
                        })
                      }, (tag: DetailTag, tagIndex: number) => `${tagIndex}:${tag.name}:${tag.tagType}:${tag.link}`)
                    }.width('100%').padding({ left: 52, top: 4, bottom: 4 })
                  }
                }.width('100%')
              }, (group: DetailTagGroup, index: number) => `${index}:${group.name}:${group.views}:${group.link}:${JSON.stringify(group.tags)}`)
              Blank().height(8)
            }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16 })
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.viewModel.initialize(context.pathInfo.param as TagsDetailParams | undefined);
    })
  }
}

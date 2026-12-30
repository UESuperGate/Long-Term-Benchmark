import { wikiTheme } from '../configuration/WikiTheme';
import { common } from '@kit.AbilityKit'
import { RecentEditsFilterOption, RecentEditsFilterSection, recentEditsFilterSections,
  SuggestedEditsRecentEditsFilterPageViewModel } from './viewmodel/SuggestedEditsRecentEditsFilterPageViewModel';

@Builder
export function SuggestedEditsRecentEditsFilterPageBuilder() {
  SuggestedEditsRecentEditsFilterPage();
}

@ComponentV2
export struct SuggestedEditsRecentEditsFilterPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private vm: SuggestedEditsRecentEditsFilterPageViewModel = new SuggestedEditsRecentEditsFilterPageViewModel();

  @Builder
  private optionRow(option: RecentEditsFilterOption) {
    Row() {
      Column() {
        Text(option.title)
          .fontSize(16)
          .fontColor(wikiTheme.primary);
        if (option.description) {
          Text(option.description)
            .fontSize(14)
            .fontColor(wikiTheme.secondary);
        }
      }
      .layoutWeight(1)
      .padding({ left: 24, right: 8, top: 12, bottom: 12 })
      .alignItems(HorizontalAlign.Start);
      if (this.vm.isSelected(option.id)) {
        Image(option.multiple ? $r('app.media.ic_check_borderless') : $r('app.media.ic_baseline_radio_button_checked_24'))
          .width(20)
          .height(20)
          .fillColor(wikiTheme.progressive)
          .margin({ right: 14 });
      } else {
        Blank().width(20).height(20).margin({ right: 14 });
      }
    }
    .width('100%')
    .backgroundColor(wikiTheme.paper)
    .onClick(() => this.vm.toggle(option));
  }

  @Builder
  private sectionView(section: RecentEditsFilterSection) {
    Column() {
      Text(section.title)
        .height(46)
        .margin({ left: 24 })
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(wikiTheme.progressive);
      Divider().strokeWidth(0.5).color(wikiTheme.border);
      // FOREACH-KEY: Filter option labels and descriptions are constant; selection changes in the key.
      ForEach(section.options, (option: RecentEditsFilterOption) => {
        this.optionRow(option);
      }, (option: RecentEditsFilterOption) => `${option.id}-${this.vm.isSelected(option.id)}`);
    }
    .width('100%')
    .padding({ top: 16 })
    .alignItems(HorizontalAlign.Start);
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹')
            .fontSize(30)
            .fontColor(wikiTheme.primary)
            .width(56)
            .textAlign(TextAlign.Center)
            .onClick(() => this.pathStack.pop(-1));
          Text($r('app.string.patroller_tasks_filters_title'))
            .fontSize(20)
            .fontWeight(FontWeight.Medium)
            .fontColor(wikiTheme.primary)
            .layoutWeight(1);
          if (this.vm.canReset()) {
            Text($r('app.string.patroller_tasks_filters_reset'))
              .fontSize(14)
              .fontColor(wikiTheme.progressive)
              .padding({ left: 12, right: 16, top: 12, bottom: 12 })
              .onClick(() => this.vm.reset());
          }
        }
        .height(56)
        .width('100%')
        .justifyContent(FlexAlign.Start)
        .backgroundColor(wikiTheme.paper);
        Scroll() {
          Column() {
            // FOREACH-KEY: Section titles and option lists are constant; option selection is read by the nested rows.
            ForEach(recentEditsFilterSections, (section: RecentEditsFilterSection) => {
              this.sectionView(section);
            }, (section: RecentEditsFilterSection, index: number) =>
              `${index}:${section.options.map((option: RecentEditsFilterOption) => this.vm.isSelected(option.id)).join(',')}`);
          }
          .width('100%')
          .padding({ bottom: 24 })
          .alignItems(HorizontalAlign.Start);
        }
        .layoutWeight(1)
        .align(Alignment.TopStart);
      }
      .height('100%')
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(wikiTheme.paper);
    }
    .hideTitleBar(true)
    .backgroundColor(wikiTheme.paper)
    .onBackPressed(() => {
      this.pathStack.pop(-1)
      return true
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      this.vm.initialize(this.getUIContext().getHostContext() as common.UIAbilityContext)
    });
  }
}

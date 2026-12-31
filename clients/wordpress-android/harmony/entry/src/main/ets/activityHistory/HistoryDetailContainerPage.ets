import { HistoryDiff, HistoryRevision, HistoryDetailArguments } from './model/HistoryDetailContainerPage/HistoryRevision';
import { HistoryDetailContainerPageViewModel } from './viewmodel/HistoryDetailContainerPageViewModel';

@Builder
export function HistoryDetailContainerPageBuilder() { HistoryDetailContainerPage() }

// The hosting activity can embed this component and pass the same revision arguments.
@ComponentV2
export struct HistoryDetailContainerContent {
  @Param revisions: HistoryRevision[] = [];
  @Param currentRevisionId: number = 0;
  @Event onLoad: (revision: HistoryRevision) => void = () => {};
  @Event onRevisionChanged: (revision: HistoryRevision) => void = () => {};
  @Local private model: HistoryDetailContainerPageViewModel = new HistoryDetailContainerPageViewModel();
  private swiper: SwiperController = new SwiperController();

  aboutToAppear(): void {
    this.model.setRevisions(this.revisions, this.currentRevisionId);
  }

  @Builder
  private diffText(diffs: HistoryDiff[], title: boolean) {
    Text() {
      ForEach(diffs, (diff: HistoryDiff, index: number) => {
        if (diff.operation === 'ADD') {
          Span(title && index === diffs.length - 1 ? diff.value.replace(/\n+$/, '') : diff.value)
            .decoration({ type: TextDecorationType.Underline, color: $r('app.color.colorPrimary') })
        } else if (diff.operation === 'DELETE') {
          Span(title && index === diffs.length - 1 ? diff.value.replace(/\n+$/, '') : diff.value)
            .decoration({ type: TextDecorationType.LineThrough, color: $r('app.color.colorError') })
            .fontColor($r('app.color.colorError'))
            .backgroundColor($r('app.color.post_history_underlying_background'))
        } else {
          Span(title && index === diffs.length - 1 ? diff.value.replace(/\n+$/, '') : diff.value)
        }
      }, (diff: HistoryDiff, index: number) => `${index}-${diff.operation}-${diff.value}`)
    }
    .fontFamily('serif')
    .fontWeight(title ? FontWeight.Bold : FontWeight.Normal)
    .fontSize(title ? 24 : 16)
    .padding(16)
    .width('100%')
    .textSelectable(TextSelectableMode.SELECTABLE_UNFOCUSABLE)
  }

  @Builder
  private revisionDiff(revision: HistoryRevision) {
    Scroll() {
      Column() {
        this.diffText(revision.titleDiffs, true)
        Divider().margin({ left: 16, right: 16 })
        this.diffText(revision.contentDiffs, false)
      }.width('100%').alignItems(HorizontalAlign.Start)
    }.width('100%').height('100%').align(Alignment.TopStart)
  }

  build() {
    Column() {
      if (this.model.revisions.length > 0) {
        Row() {
          Text(this.model.revisions[this.model.position].timeSpan).layoutWeight(1)
          Button(this.model.visualPreview ? $r('app.string.history_preview_html') : $r('app.string.history_preview_visual'))
            .onClick(() => { this.model.visualPreview = !this.model.visualPreview; })
          Button($r('app.string.history_load_dialog_button_positive')).onClick(() => {
            this.onLoad(this.model.revisions[this.model.position]);
          })
        }.width('100%').padding({ left: 16, right: 16 })

        if (this.model.visualPreview) {
          Scroll() {
            Column() {
              if (this.model.revisions[this.model.position].postTitle.length > 0) {
                Text(this.model.revisions[this.model.position].postTitle).fontFamily('serif').fontSize(24).fontWeight(FontWeight.Bold).padding(16)
              } else {
                Text($r('app.string.history_no_title')).fontFamily('serif').fontSize(24).fontWeight(FontWeight.Bold).padding(16)
              }
              Divider().margin({ left: 16, right: 16 })
              // TODO(data-layer): Render the stored HTML with the editor's media and shortcode support.
              Text(this.model.revisions[this.model.position].postContent).fontFamily('serif').padding(16).textSelectable(TextSelectableMode.SELECTABLE_UNFOCUSABLE)
            }.width('100%').alignItems(HorizontalAlign.Start)
          }.width('100%').layoutWeight(1).align(Alignment.TopStart)
        } else {
          Swiper(this.swiper) {
            // FOREACH-KEY: revision id is stable; row content tied to full revision object
            ForEach(this.model.revisions, (revision: HistoryRevision) => {
              this.revisionDiff(revision)
            }, (revision: HistoryRevision) => `${revision.revisionId}`)
          }.index(this.model.position).indicator(false).loop(false).layoutWeight(1)
          .onChange((index: number) => {
            this.model.select(index);
            this.onRevisionChanged(this.model.revisions[index]);
          })
        }

        Divider()
        Row() {
          if (!this.model.visualPreview) {
            Button($r('app.string.history_detail_button_previous')).enabled(this.model.position > 0)
              .onClick(() => { this.swiper.showPrevious(); })
          }
          Blank()
          if (this.model.revisions[this.model.position].totalAdditions > 0) {
            Text(`+ ${this.model.revisions[this.model.position].totalAdditions}`).margin({ left: 4, right: 4 })
          }
          if (this.model.revisions[this.model.position].totalDeletions > 0) {
            Text(`− ${this.model.revisions[this.model.position].totalDeletions}`).margin({ left: 4, right: 4 })
          }
          Blank()
          if (!this.model.visualPreview) {
            Button($r('app.string.history_detail_button_next'))
              .enabled(this.model.position < this.model.revisions.length - 1)
              .onClick(() => { this.swiper.showNext(); })
          }
        }.width('100%').padding(16)
      }
    }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
      .backgroundColor($r('app.color.post_history_underlying_background'))
  }
}

@ComponentV2
export struct HistoryDetailContainerPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private revisions: HistoryRevision[] = [];
  @Local private currentRevisionId: number = 0;

  build() {
    NavDestination() {
      HistoryDetailContainerContent({
        revisions: this.revisions,
        currentRevisionId: this.currentRevisionId,
        onLoad: (revision: HistoryRevision) => { this.pathStack.pop(revision); }
      })
    }.hideTitleBar(true).backgroundColor($r('app.color.post_history_underlying_background')).onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const args = context.pathInfo.param as HistoryDetailArguments;
      if (args && args.revisions) {
        this.revisions = args.revisions;
        this.currentRevisionId = args.currentRevisionId;
      }
    })
  }
}

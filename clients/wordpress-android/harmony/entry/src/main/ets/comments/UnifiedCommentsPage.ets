import { UnifiedCommentNavParams } from '../navigation/CommonRouteParams';
import { UnifiedCommentsPageViewModel } from './viewmodel/UnifiedCommentsPageViewModel';
import { CommentItem } from './model/UnifiedCommentsPage/CommentItem';
import { selectedSiteStore } from '../sites/SelectedSiteStore';

@Builder
export function UnifiedCommentsPageBuilder() { UnifiedCommentsPage() }

@ComponentV2
export struct UnifiedCommentsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: UnifiedCommentsPageViewModel = new UnifiedCommentsPageViewModel();

  @Builder
  filterTab(index: number, title: Resource) {
    Text(title).fontSize(14).padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .fontWeight(this.vm.filter === index ? FontWeight.Bold : FontWeight.Normal)
      .onClick(() => { if (this.vm.selectedIds.length === 0) { this.vm.filter = index; void this.vm.refresh() } })
  }

  @Builder
  confirmationSheet() {
    Column() {
      Text($r('app.string.delete')).fontSize(20)
      Row({ space: 16 }) {
        Button($r('app.string.cancel')).onClick(() => { this.vm.confirmation = false })
        Button($r('app.string.delete')).onClick(() => {
          void this.vm.confirmPending();
        })
      }.margin({ top: 24 })
    }.padding(24).width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => {
            if (this.vm.selectedIds.length > 0) { this.vm.selectedIds = [] } else { this.pathStack.pop() }
          })
          if (this.vm.selectedIds.length > 0) {
            Text(this.vm.selectedIds.length.toString()).fontSize(20).margin({ left: 24 })
          } else {
            Text($r('app.string.comments')).fontSize(20).margin({ left: 24 })
          }
        }.height(56).width('100%').padding({ left: 16, right: 16 })
        Scroll() {
          Row() {
            this.filterTab(0, $r('app.string.comment_status_all'))
            this.filterTab(1, $r('app.string.comment_status_unapproved'))
            this.filterTab(2, $r('app.string.comment_status_unreplied'))
            this.filterTab(3, $r('app.string.comment_status_approved'))
            this.filterTab(4, $r('app.string.comment_status_spam'))
            this.filterTab(5, $r('app.string.comment_status_trash'))
          }
        }.scrollable(ScrollDirection.Horizontal).width('100%')
        if (this.vm.selectedIds.length > 0) {
          Row({ space: 16 }) {
            Button($r('app.string.approve')).onClick(() => { void this.vm.moderate('approve') })
            Button($r('app.string.mnu_comment_spam')).onClick(() => { void this.vm.moderate('spam') })
            Button($r('app.string.delete')).onClick(() => { void this.vm.moderate('trash') })
          }.width('100%').padding(8)
        }
        if (this.vm.state === 'loading') {
          Column() {
            LoadingProgress().width(48).height(48)
            Text($r('app.string.loading')).margin({ top: 16 })
          }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'empty' || this.vm.state === 'error') {
          Column() {
            Text($r('app.string.comments_empty_list')).textAlign(TextAlign.Center)
          }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.vm.comments, (item: CommentItem) => {
              ListItem() {
                Column() {
                  Text(item.author).fontSize(16).fontWeight(FontWeight.Medium)
                  Text(item.content).fontSize(14).margin({ top: 8 })
                  Text(item.postTitle).fontSize(12).margin({ top: 8 })
                  Text(item.date).fontSize(12)
                }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
                  .onClick(() => {
                    if (this.vm.selectedIds.length > 0) { this.vm.select(item.id) }
                    else {
                      const nav: UnifiedCommentNavParams = {
                        commentId: item.id,
                        status: item.status
                      };
                      this.pathStack.pushPathByName('CommentsDetailPage', nav);
                    }
                  })
                  .gesture(LongPressGesture().onAction(() => { this.vm.select(item.id) }))
              }
            }, (item: CommentItem) => item.id.toString() + item.content + item.status)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        void (async () => {
          const site = await selectedSiteStore.getSelectedSite();
          this.vm.attachSite(site);
          if (site === null) {
            this.pathStack.pop();
            return;
          }
          await this.vm.refresh();
        })();
      })
      .bindSheet(this.vm.confirmation, this.confirmationSheet(), { showClose: false, onDisappear: () => { this.vm.confirmation = false } })
  }
}
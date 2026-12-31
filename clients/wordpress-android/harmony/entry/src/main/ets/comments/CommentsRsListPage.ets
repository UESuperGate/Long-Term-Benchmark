import { UnifiedCommentNavParams } from '../navigation/CommonRouteParams';
import { CommentsRsListPageViewModel } from './viewmodel/CommentsRsListPageViewModel';
import { CommentItem } from './model/CommentsRsListPage/CommentItem';
import { selectedSiteStore } from '../sites/SelectedSiteStore';

@Builder
export function CommentsRsListPageBuilder() { CommentsRsListPage() }

@ComponentV2
export struct CommentsRsListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: CommentsRsListPageViewModel = new CommentsRsListPageViewModel();

  @Builder
  tab(index: number, title: Resource) {
    Text(title).fontSize(14).padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .fontWeight(this.vm.tab === index ? FontWeight.Bold : FontWeight.Normal)
      .onClick(() => { this.vm.tab = index; this.vm.selected = []; void this.vm.reload() })
  }
  @Builder
  actions() {
    Menu() {
      MenuItem({ content: $r('app.string.mnu_comment_spam') }).onClick(() => { this.vm.action('spam') })
      MenuItem({ content: $r('app.string.mnu_comment_trash') }).onClick(() => { this.vm.action('trash') })
      MenuItem({ content: $r('app.string.mnu_comment_delete_permanently') }).onClick(() => { this.vm.action('delete') })
    }
  }
  @Builder
  confirmation() {
    Column() {
      Text(this.vm.pendingAction === 'trash' ? $r('app.string.trash') : $r('app.string.delete')).fontSize(20)
      Text($r('app.string.dlg_sure_to_delete_comment')).margin({ top: 16 })
      Row({ space: 16 }) {
        Button($r('app.string.cancel')).onClick(() => { this.vm.confirmation = false })
        Button($r('app.string.delete')).onClick(() => { void this.vm.confirmAction(); })
      }.margin({ top: 24 })
    }.padding(24).width('100%')
  }
  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => {
            if (this.vm.selected.length > 0) { this.vm.selected = [] }
            else if (this.vm.searchOpen) { this.vm.searchOpen = false; this.vm.query = '' }
            else { this.pathStack.pop() }
          })
          if (this.vm.selected.length > 0) {
            Text(this.vm.selected.length.toString()).fontSize(20).layoutWeight(1).margin({ left: 16 })
            Text($r('app.string.mnu_comment_approve')).onClick(() => { this.vm.action('approve') }).enabled(this.vm.canModerate)
            Text('⋮').fontSize(24).padding(8).bindMenu(this.actions)
          } else if (this.vm.searchOpen) {
            TextInput({ placeholder: $r('app.string.comments_rs_search_prompt'), text: this.vm.query })
              .layoutWeight(1).onChange((v: string) => { this.vm.onQueryChange(v) })
          } else {
            Text($r('app.string.comments')).fontSize(20).layoutWeight(1).margin({ left: 16 })
            Text('☷').fontSize(22).padding(8).onClick(() => { void this.vm.toggleDensity() })
            Text('⌕').fontSize(24).padding(8).onClick(() => { this.vm.searchOpen = true })
          }
        }.height(56).width('100%').padding({ left: 16, right: 16 })
        Scroll() {
          Row() {
            this.tab(0, $r('app.string.comment_status_all'))
            this.tab(1, $r('app.string.comment_status_unapproved'))
            this.tab(2, $r('app.string.comment_status_unreplied'))
            this.tab(3, $r('app.string.comment_status_approved'))
            this.tab(4, $r('app.string.comment_status_spam'))
            this.tab(5, $r('app.string.comment_status_trash'))
          }
        }.scrollable(ScrollDirection.Horizontal).width('100%').align(Alignment.Start)
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(48).height(48) }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'empty' || this.vm.state === 'error') {
          Column() { Text($r('app.string.comments_empty_list')).textAlign(TextAlign.Center) }
            .layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        } else {
          List() {
            ForEach(this.vm.items, (item: CommentItem) => {
              ListItem() {
                Column() {
                  Text(item.author).fontSize(16).fontWeight(FontWeight.Medium)
                  Text(item.snippet).fontSize(14).maxLines(this.vm.compact ? 1 : 3)
                  Text(item.postTitle).fontSize(12)
                  Text(item.date).fontSize(12)
                }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
                  .onClick(() => {
                    if (this.vm.selected.length > 0) { this.vm.select(item.id) }
                    else {
                      const nav: UnifiedCommentNavParams = {
                        commentId: item.id,
                        postId: item.postId,
                        status: item.status
                      };
                      this.pathStack.pushPathByName('UnifiedCommentsDetailsPage', nav);
                    }
                  })
                  .gesture(LongPressGesture().onAction(() => { this.vm.select(item.id) }))
              }
            }, (item: CommentItem) => item.id.toString() + item.snippet + item.status)
          }.layoutWeight(1)
        }
      }.width('100%').height('100%')
    }.hideTitleBar(true).backgroundColor($r('app.color.white'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack;
        void (async () => {
          const site = await selectedSiteStore.getSelectedSite();
          if (site === null) {
            this.pathStack.pop();
            return;
          }
          await this.vm.init(site);
        })();
      })
      .bindSheet(this.vm.confirmation, this.confirmation(), { showClose: false, onDisappear: () => { this.vm.confirmation = false } })
  }
}
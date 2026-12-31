import { ReaderCommentItem, ReaderCommentListArguments } from './model/ReaderCommentListPage/ReaderCommentItem';
import { ReaderCommentListPageViewModel } from './viewmodel/ReaderCommentListPageViewModel';
import { ReaderBlogIdRouteParams, UnifiedCommentsEditRouteParams } from '../navigation/CommonRouteParams';
import { promptAction } from '@kit.ArkUI';

@Builder
export function ReaderCommentListPageBuilder() { ReaderCommentListPage() }

@ComponentV2
export struct ReaderCommentListPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: ReaderCommentListPageViewModel = new ReaderCommentListPageViewModel();
  @Local expanded: boolean = false;
  @Local collapseDialog: boolean = false;

  @Builder
  commentRow(item: ReaderCommentItem) {
    Column() {
      if (item.level === 0) { Divider().margin({ left: 24, top: 8, bottom: 4 }) }
      Column() {
        Row() {
          Row({ space: 12 }) {
            Image(item.avatar).width(40).height(40).borderRadius(20)
            Column() {
              Row({ space: 8 }) {
                Text(item.author).fontWeight(FontWeight.Medium).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                if (item.isPostAuthor) { Text($r('app.string.comment_author_badge')).fontSize(10) }
              }
              Text(item.date).fontSize(14)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }.layoutWeight(1).onClick(() => {
            if (item.authorBlogId > 0) {
              const blogParams: ReaderBlogIdRouteParams = { blog_id: item.authorBlogId };
              this.pathStack.pushPathByName('ReaderBlogPage', blogParams);
            }
          })
          Text(this.vm.canModerate ? '⋮' : '↗').fontSize(24).onClick(() => { this.vm.menuId = item.id })
            .bindSheet(this.vm.menuId === item.id, this.moderationMenu(), {
              showClose: false, onDisappear: () => { this.vm.menuId = 0 }
            })
        }.width('100%')
        Text(item.text).width('100%').margin({ top: 8, bottom: 8 })
        Row({ space: 12 }) {
          if (this.vm.loggedIn) {
            Text($r('app.string.reply')).onClick(() => { this.vm.toggleReply(item.id) })
          }
          if (this.vm.canLike) {
            Text(`${item.liked ? '♥' : '♡'} ${item.likes}`).onClick(() => {
              if (this.vm.loggedIn) { this.vm.toggleLike(item) }
            })
          }
          if (item.pending) { LoadingProgress().width(20).height(20) }
        }.height(24)
      }.alignItems(HorizontalAlign.Start).padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .margin({ left: Math.min(item.level, 2) * 24 })
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder
  moderationMenu() {
    Column() {
      if (this.vm.canModerate) {
        Text($r('app.string.reader_comment_menu_unapprove')).onClick(() => { this.vm.moderate(this.vm.menuId) })
        Text($r('app.string.reader_comment_menu_spam')).onClick(() => { this.vm.moderate(this.vm.menuId) })
        Text($r('app.string.reader_comment_menu_trash')).onClick(() => { this.vm.moderate(this.vm.menuId) })
        Divider()
        Text($r('app.string.reader_comment_menu_edit')).onClick(() => {
          const editParams: UnifiedCommentsEditRouteParams = {
            blog_id: this.vm.blogId,
            post_id: this.vm.postId,
            comment_id: this.vm.menuId
          };
          this.pathStack.pushPathByName('UnifiedCommentsEditPage', editParams);
          this.vm.menuId = 0;
        })
      }
      Text($r('app.string.reader_comment_menu_share')).onClick(() => {
        // TODO(data-layer): share the selected comment short URL via a system share intent.
        this.vm.menuId = 0; this.vm.notice = true
      })
      Text($r('app.string.cancel')).onClick(() => { this.vm.menuId = 0 })
    }.padding(16).alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder
  expandedEditor() {
    Column() {
      Row() {
        Text($r('app.string.comment')).fontSize(20).layoutWeight(1)
        Text($r('app.string.send')).onClick(() => { this.vm.submit(); this.expanded = false })
      }.width('100%')
      TextArea({ text: this.vm.draft, placeholder: $r('app.string.reader_hint_comment_on_post') })
        .layoutWeight(1).onChange((value: string) => { this.vm.draft = value })
      Text($r('app.string.cancel')).onClick(() => {
        this.collapseDialog = true;
      })
    }.width('100%').height('100%').padding(16)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Text('‹').fontSize(30).onClick(() => { this.pathStack.pop() })
          Text($r('app.string.comments')).fontSize(20).layoutWeight(1).margin({ left: 16 })
          if (this.vm.loggedIn) {
            Text(this.vm.following ? $r('app.string.reader_follow_comments_unfollow_conversation') :
              $r('app.string.reader_btn_follow'))
              .onClick(() => { this.vm.following = !this.vm.following }) // TODO(data-layer): update follow state.
          }
        }.height(56).width('100%').padding({ left: 16, right: 16 })
        Stack({ alignContent: Alignment.Center }) {
          if (this.vm.state === 'loading') { LoadingProgress().width(40).height(40) }
          else if (this.vm.comments.length === 0) {
            Text(this.vm.state === 'offline' ? $r('app.string.no_network_message') : $r('app.string.reader_empty_comments'))
          } else {
            List() {
              ForEach(this.vm.comments, (item: ReaderCommentItem) => {
                ListItem() { this.commentRow(item) }
              }, (item: ReaderCommentItem) => `${item.id}-${item.liked}-${item.likes}-${item.pending}-${item.text}-${this.vm.replyId}`)
            }.width('100%').height('100%')
          }
        }.layoutWeight(1).width('100%')
        if (this.vm.loggedIn && this.vm.commentsOpen) {
          Divider()
          Row({ space: 8 }) {
            Text('⌃').fontSize(24).onClick(() => { this.expanded = true })
              .bindSheet(this.expanded, this.expandedEditor(), {
                height: '100%', showClose: false, onDisappear: () => { this.expanded = false }
              })
            TextArea({ text: this.vm.draft, placeholder: this.vm.replyId === 0 ?
              $r('app.string.reader_hint_comment_on_post') : $r('app.string.reader_hint_comment_on_comment') })
              .layoutWeight(1).onChange((value: string) => { this.vm.draft = value })
            Text($r('app.string.send')).enabled(this.vm.draft.trim().length > 0)
              .onClick(() => { this.vm.submit() })
          }.width('100%').padding({ left: 4, right: 16, top: 4, bottom: 4 })
        } else if (this.vm.loggedIn && !this.vm.commentsOpen) {
          Text($r('app.string.reader_label_comments_closed')).width('100%').textAlign(TextAlign.Center)
            .padding({ top: 12, bottom: 12 })
        }
        if (this.vm.notice) {
          Text($r('app.string.comment_moderation_error')).onClick(() => { this.vm.notice = false })
        }
        if (this.collapseDialog) {
          Column() {
            Text($r('app.string.comment_reply_unsent')).padding(16)
            Row() {
              Button($r('app.string.comment_reply_keep_editing'))
                .onClick(() => { this.collapseDialog = false; })
              Button($r('app.string.comment_reply_save_draft'))
                .onClick(() => { this.collapseDialog = false; this.expanded = false; })
            }
          }.width('100%').padding(16).backgroundColor(Color.White)
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack;
      this.vm.initialize((ctx.pathInfo.param ?? {}) as ReaderCommentListArguments) })
  }
}

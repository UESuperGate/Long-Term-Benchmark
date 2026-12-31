import { UnifiedCommentsDetailsPageViewModel, UnifiedDetailComment } from './viewmodel/UnifiedCommentsDetailsPageViewModel';
import { selectedSiteStore } from '../sites/SelectedSiteStore';

interface UnifiedDetailParams {
  key_remote_comment_id?: number;
  siteId?: number;
  // TODO(data-layer): temporary injected data until browsing session/repository integration.
  comments?: UnifiedDetailComment[];
}

@Builder
export function UnifiedCommentsDetailsPageBuilder() { UnifiedCommentsDetailsPage() }

@ComponentV2
export struct UnifiedCommentsDetailsPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local vm: UnifiedCommentsDetailsPageViewModel = new UnifiedCommentsDetailsPageViewModel();

  private edit(): void {
    this.pathStack.pushPathByName('UnifiedCommentsEditPage', {
      siteId: this.vm.siteId, commentId: this.vm.commentId
    }, () => {
      void this.vm.loadInitial(this.vm.commentId);
    });
  }

  @Builder
  overflow(item: UnifiedDetailComment) {
    Menu() {
      if (item.canModerate && item.status === 'approved') {
        MenuItem({ content: $r('app.string.mnu_comment_unapprove') }).onClick(() => this.vm.perform('unapprove'))
      }
      if (item.canModerate && item.status !== 'trash' && item.status !== 'spam') {
        MenuItem({ content: $r('app.string.edit') }).onClick(() => this.edit())
      }
      if (item.commentUrl.length > 0) {
        MenuItem({ content: $r('app.string.copy_link_address') }).onClick(() => this.vm.perform('copyLink'))
        MenuItem({ content: $r('app.string.share_link') }).onClick(() => this.vm.perform('shareLink'))
      }
    }
  }

  @Builder
  commentContent(item: UnifiedDetailComment) {
    Column() {
      Scroll() {
        Column() {
          Row() {
            Text(item.statusLabel).layoutWeight(1)
            Button($r('app.string.more')).bindMenu(this.overflow(item))
          }.width('100%')
          Row({ space: 12 }) {
            if (item.avatar.length > 0) { Image(item.avatar).width(40).height(40).borderRadius(20) }
            Column() {
              Text(item.author).onClick(() => { this.vm.authorOpen = true; })
                .bindSheet(this.vm.authorOpen, this.authorSheet(), { showClose: false, backgroundColor: $r('app.color.background'), onDisappear: () => { this.vm.authorOpen = false; } })
              Text(item.postTitle).onClick(() => {
                // UNWIRED: UnifiedCommentDetailsFragment.kt:186 — post and blog IDs required.
              })
              Text(item.date)
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }.padding({ top: 12 }).width('100%')
          if (item.parentAuthor.length > 0) {
            Divider()
            Column() { Text(item.parentAuthor); Text(item.parentSnippet) }
              .padding({ top: 10, bottom: 10 }).width('100%').alignItems(HorizontalAlign.Start)
          }
          Divider()
          Text(item.content).width('100%').padding({ top: 12, bottom: 8 })
          Row() {
            Button($r('app.string.reply')).onClick(() => { this.vm.replyOpen = true; })
              .bindSheet(this.vm.replyOpen, this.replySheet(), { showClose: false, backgroundColor: $r('app.color.background'), onDisappear: () => { this.vm.replyOpen = false; } })
            if (item.canLike) {
              Button($r('app.string.reader_label_like')).onClick(() => this.vm.perform('like'))
            }
          }.width('100%')
        }.padding({ left: 16, right: 16, top: 12, bottom: 12 })
          .width('100%').alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).align(Alignment.TopStart)
      if (item.canModerate && item.status !== 'deleted') {
        Column({ space: 8 }) {
          if (item.status === 'spam' || item.status === 'trash') {
            Button(item.status === 'spam' ? $r('app.string.mnu_comment_unspam') : $r('app.string.mnu_comment_untrash'))
              .enabled(!this.vm.pending).width('100%').onClick(() => this.vm.perform('restore'))
            Button($r('app.string.mnu_comment_delete_permanently')).enabled(!this.vm.pending)
              .width('100%').onClick(() => { this.vm.confirmDelete = true; })
          } else {
            if (item.status === 'unapproved') {
              Button($r('app.string.mnu_comment_approve')).enabled(!this.vm.pending)
                .width('100%').onClick(() => this.vm.perform('approve'))
            }
            Row({ space: 8 }) {
              Button($r('app.string.mnu_comment_spam')).layoutWeight(1).enabled(!this.vm.pending)
                .onClick(() => this.vm.perform('spam'))
              Button($r('app.string.mnu_comment_trash')).layoutWeight(1).enabled(!this.vm.pending)
                .onClick(() => {
                  if (item.replyCount === 0) { this.vm.perform('trash'); }
                  else { this.vm.confirmTrash = true; }
                })
            }.width('100%')
          }
        }.padding(16).width('100%')
      }
    }.height('100%').width('100%')
  }

  @Builder
  replySheet() {
    Column() {
      Row() {
        Text($r('app.string.reply')).layoutWeight(1)
        Button($r('app.string.send')).enabled(this.vm.reply.trim().length > 0 && !this.vm.loading)
          .onClick(() => { this.vm.replyOpen = false; this.vm.perform('reply'); })
      }.width('100%')
      TextArea({ text: this.vm.reply, placeholder: $r('app.string.reader_hint_comment_on_post') })
        .height(120).onChange((text: string) => {
          this.vm.reply = text;
          void this.vm.persistDraft();
        })
    }.padding(16).width('100%')
  }

  @Builder
  authorSheet() {
    Column({ space: 8 }) {
      if (this.vm.comments.length > this.vm.currentIndex) {
        Text(this.vm.comments[this.vm.currentIndex].author)
        Text(this.vm.comments[this.vm.currentIndex].bio)
        Text(this.vm.comments[this.vm.currentIndex].date)
        Text(this.vm.comments[this.vm.currentIndex].website)
        Text(this.vm.comments[this.vm.currentIndex].email)
        Text(this.vm.comments[this.vm.currentIndex].ipAddress)
      }
    }.padding(16).width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  confirmations() {
    Column({ space: 12 }) {
      if (this.vm.draftPrompt) {
        Text($r('app.string.comment_reply_unsent'))
        Button($r('app.string.comment_reply_save_draft')).onClick(() => {
          this.vm.draftPrompt = false; this.vm.replyOpen = false;
        })
        Button($r('app.string.comment_reply_delete_draft')).onClick(() => {
          this.vm.reply = ''; this.vm.draftPrompt = false; this.vm.replyOpen = false;
        })
        Button($r('app.string.comment_reply_keep_editing')).onClick(() => {
          this.vm.draftPrompt = false; this.vm.replyOpen = true;
        })
      } else {
        Text(this.vm.confirmDelete ? $r('app.string.dlg_sure_to_delete_comment') :
          $r('app.string.dlg_confirm_trash_comments'))
        Row() {
          Button($r('app.string.cancel')).onClick(() => {
            this.vm.confirmTrash = false; this.vm.confirmDelete = false;
          })
          Button(this.vm.confirmDelete ? $r('app.string.delete') : $r('app.string.dlg_confirm_action_trash'))
            .onClick(() => {
              const action = this.vm.confirmDelete ? 'delete' : 'trash';
              this.vm.confirmTrash = false; this.vm.confirmDelete = false; this.vm.perform(action);
            })
        }
      }
    }.padding(16).backgroundColor($r('app.color.background'))
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop())
          Text($r('app.string.comment')).layoutWeight(1)
        }.width('100%')
        Stack({ alignContent: Alignment.Center }) {
          Swiper() {
            ForEach(this.vm.comments, (item: UnifiedDetailComment) => {
              this.commentContent(item)
            }, (item: UnifiedDetailComment) => item.id.toString() + item.status + item.author +
              item.content + item.postTitle + item.date + item.parentAuthor + item.parentSnippet +
              item.canModerate + item.canLike + item.liked + item.replyCount)
          }.index(this.vm.currentIndex).indicator(false).loop(false)
            .onChange((index: number) => this.vm.select(index)).width('100%').height('100%')
          if (this.vm.loading) { LoadingProgress().width(40).height(40) }
          if (this.vm.draftPrompt || this.vm.confirmTrash || this.vm.confirmDelete) { this.confirmations() }
        }.layoutWeight(1).width('100%')
      }.width('100%').height('100%')
    }
    .hideTitleBar(true).backgroundColor($r('app.color.white'))
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack;
      const params = ctx.pathInfo.param as UnifiedDetailParams;
      void (async () => {
        const params = ctx.pathInfo.param as UnifiedDetailParams;
        const site = await selectedSiteStore.getSelectedSite();
        if (site === null) {
          this.pathStack.pop();
          return;
        }
        this.vm.attachSite(site);
        if (params !== undefined) {
          if (params.key_remote_comment_id !== undefined) {
            this.vm.commentId = params.key_remote_comment_id;
          }
          if (params.comments !== undefined) {
            this.vm.receive(params.comments);
            return;
          }
        }
        const ok = await this.vm.loadInitial(this.vm.commentId);
        if (!ok) {
          setTimeout(() => { this.pathStack.pop(); }, 1200);
        }
      })();
    })
    .onBackPressed(() => {
      if (this.vm.replyOpen) { this.vm.dismissReply(); return true; }
      if (this.vm.authorOpen) { this.vm.authorOpen = false; return true; }
      this.pathStack.pop(); return true;
    })
  }
}

// Embedded comment content shared by the notification and site-comment hosts.
@ComponentV2
export struct CommentDetailContent {
  @Param author: string = '';
  @Param postTitle: string = '';
  @Param date: string = '';
  @Param status: string = '';
  @Param content: string = '';
  @Param avatar: string = '';
  @Param showActions: boolean = false;
  @Param canModerate: boolean = false;
  @Param canSpam: boolean = false;
  @Param canLike: boolean = false;
  @Param canEdit: boolean = false;
  @Param canTrash: boolean = false;
  @Param canReply: boolean = false;
  @Param isApproved: boolean = false;
  @Param isSpam: boolean = false;
  @Param isTrash: boolean = false;
  @Param replyText: string = '';
  @Event onReplyChange: (text: string) => void = () => {};
  @Event onAction: (action: string) => void = () => {};
  @Local confirmDelete: boolean = false;

  build() {
    Column() {
      Scroll() {
        Column() {
          Row({ space: 12 }) {
            if (this.avatar.length > 0) {
              Image(this.avatar).width(40).height(40).borderRadius(20)
            }
            Column() {
              Text(this.author).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.postTitle).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .onClick(() => this.onAction('post'))
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            Column() {
              Text(this.date)
              Text(this.status)
            }.alignItems(HorizontalAlign.End)
          }.width('100%')
          Text(this.content).width('100%').padding({ top: 12 })
          if (this.showActions) {
            Row() {
              if (this.canModerate) {
                Button($r('app.string.mnu_comment_approve'))
                  .onClick(() => this.onAction(this.isApproved ? 'unapprove' : 'approve'))
                  .layoutWeight(1)
              }
              if (this.canSpam) {
                Button($r('app.string.mnu_comment_spam'))
                  .onClick(() => this.onAction(this.isSpam ? 'unspam' : 'spam')).layoutWeight(1)
              }
              if (this.canLike) {
                Button($r('app.string.reader_label_like')).onClick(() => this.onAction('like')).layoutWeight(1)
              }
              if (this.canTrash || this.canEdit) {
                Button($r('app.string.more')).layoutWeight(1).bindMenu([
                  { value: $r('app.string.edit'), action: () => this.onAction('edit') },
                  { value: $r('app.string.mnu_comment_trash'), action: () => {
                    if (this.isSpam || this.isTrash) { this.confirmDelete = true; }
                    else { this.onAction('trash'); }
                  } }
                ])
              }
            }.width('100%')
          }
        }.padding({ left: 16, right: 16, top: 12 }).width('100%').alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).align(Alignment.TopStart)
      if (this.canReply) {
        Row() {
          Button($r('app.string.description_expand')).onClick(() => this.onAction('expandReply'))
          TextArea({ text: this.replyText, placeholder: $r('app.string.reader_hint_comment_on_comment') })
            .layoutWeight(1).onChange((text: string) => this.onReplyChange(text))
          Button($r('app.string.send'))
            .enabled(this.replyText.trim().length > 0)
            .onClick(() => this.onAction('sendReply'))
        }.width('100%')
      }
    }.width('100%').height('100%')
    .bindContentCover(this.confirmDelete, this.deleteConfirmation(), {
      onDisappear: () => { this.confirmDelete = false; }
    })
  }

  @Builder
  deleteConfirmation() {
    Column({ space: 12 }) {
      Text($r('app.string.delete'))
      Text($r('app.string.dlg_sure_to_delete_comment'))
      Row() {
        Button($r('app.string.no')).onClick(() => { this.confirmDelete = false; })
        Button($r('app.string.yes')).onClick(() => {
          this.confirmDelete = false;
          this.onAction('delete');
        })
      }
    }.padding(16)
  }
}

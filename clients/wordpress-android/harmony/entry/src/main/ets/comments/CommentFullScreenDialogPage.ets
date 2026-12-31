import { selectedSiteStore } from '../sites/SelectedSiteStore';
import { SiteRecord } from '../persistence/model/SiteRecord';
import { CommentFullScreenDialogPageViewModel } from './viewmodel/CommentFullScreenDialogPageViewModel';
import { UserSuggestion } from './data/SuggestionRepository';

export interface FullScreenCommentResult {
  reply: string;
  selectionStart: number;
  selectionEnd: number;
  confirmed: boolean;
}

export interface FullScreenCommentArguments {
  reply?: string;
  selectionStart?: number;
  selectionEnd?: number;
  siteId?: number;
}

@ComponentV2
export struct CommentFullScreenContent {
  @Param initialReply: string = '';
  @Param initialSelectionStart: number = 0;
  @Param initialSelectionEnd: number = 0;
  @Param site?: SiteRecord = undefined;
  @Event onCollapse: (result: FullScreenCommentResult) => void = () => {};
  @Event onConfirm: (result: FullScreenCommentResult) => void = () => {};
  @Event onDraftChange: (result: FullScreenCommentResult) => void = () => {};
  @Local private reply: string = '';
  @Local private selectionStart: number = 0;
  @Local private selectionEnd: number = 0;
  @Local private vm: CommentFullScreenDialogPageViewModel = new CommentFullScreenDialogPageViewModel();
  private controller: TextAreaController = new TextAreaController();

  aboutToAppear(): void {
    this.reply = this.initialReply;
    this.selectionStart = Math.max(0, Math.min(this.initialSelectionStart, this.reply.length));
    this.selectionEnd = Math.max(this.selectionStart, Math.min(this.initialSelectionEnd, this.reply.length));
    void this.vm.prepare(this.site);
    setTimeout(() => {
      this.controller.caretPosition(this.selectionEnd);
    }, 50);
  }

  private result(confirmed: boolean): FullScreenCommentResult {
    return { reply: this.reply, selectionStart: this.selectionStart,
      selectionEnd: this.selectionEnd, confirmed: confirmed };
  }

  build() {
    Column() {
      Row() {
        Image($r('app.media.ic_chevron_down_white_24dp'))
          .width(48).height(48).padding(12)
          .accessibilityText($r('app.string.description_collapse'))
          .accessibilityDescription($r('app.string.description_collapse'))
          .onClick(() => { this.onCollapse(this.result(false)); })
        Text($r('app.string.comment')).fontSize(20).fontWeight(FontWeight.Medium).layoutWeight(1)
        Image($r('app.media.ic_send_white_24dp'))
          .width(48).height(48).padding(12)
          .opacity(this.reply.trim().length > 0 ? 1 : 0.38)
          .enabled(this.reply.trim().length > 0)
          .accessibilityText($r('app.string.send'))
          .accessibilityDescription($r('app.string.send'))
          .onClick(() => { this.onConfirm(this.result(true)); })
      }.width('100%').height(56)
      if (this.vm.filtered(this.site).length > 0) {
        Column() {
          ForEach(this.vm.filtered(this.site), (s: UserSuggestion) => {
            Text(`@${s.userLogin}`).fontSize(14).padding(8)
              .onClick(() => {
                const applied = this.vm.applyMention(this.reply, this.selectionEnd, s.userLogin);
                this.reply = applied.text;
                this.selectionStart = applied.caret;
                this.selectionEnd = applied.caret;
                this.onDraftChange(this.result(false));
              })
          }, (s: UserSuggestion) => s.userLogin)
        }.width('100%').alignItems(HorizontalAlign.Start)
      }
      TextArea({ text: this.reply, placeholder: $r('app.string.reader_hint_comment_on_post'), controller: this.controller })
        .width('100%').layoutWeight(1).padding($r('app.float.margin_extra_large'))
        .backgroundColor(Color.Transparent).textAlign(TextAlign.Start)
        .onChange((value: string) => {
          this.reply = value;
          this.vm.updateMention(value, this.selectionEnd);
          this.onDraftChange(this.result(false));
        })
        .onTextSelectionChange((start: number, end: number) => {
          this.selectionStart = start; this.selectionEnd = end;
          this.vm.updateMention(this.reply, end);
          this.onDraftChange(this.result(false));
        })
        .enterKeyType(EnterKeyType.Send)
        .onSubmit(() => { if (this.reply.trim().length > 0) { this.onConfirm(this.result(true)); } })
    }.width('100%').height('100%')
  }
}

@Builder
export function CommentFullScreenDialogPageBuilder() { CommentFullScreenDialogPage() }

@ComponentV2
export struct CommentFullScreenDialogPage {
  private pathStack: NavPathStack = new NavPathStack();
  @Local private args: FullScreenCommentArguments = {};
  @Local private site?: SiteRecord = undefined;
  @Local private latest: FullScreenCommentResult = { reply: '', selectionStart: 0, selectionEnd: 0, confirmed: false };

  build() {
    NavDestination() {
      CommentFullScreenContent({ initialReply: this.args.reply ?? '',
        initialSelectionStart: this.args.selectionStart ?? 0, initialSelectionEnd: this.args.selectionEnd ?? 0,
        site: this.site,
        onDraftChange: (result: FullScreenCommentResult) => { this.latest = result; },
        onCollapse: (result: FullScreenCommentResult) => { this.latest = result; this.pathStack.pop(result); },
        onConfirm: (result: FullScreenCommentResult) => { this.latest = result; this.pathStack.pop(result); } })
    }.hideTitleBar(true).backgroundColor($r('app.color.background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.args = (context.pathInfo.param as FullScreenCommentArguments) ?? {};
      this.latest = { reply: this.args.reply ?? '', selectionStart: this.args.selectionStart ?? 0,
        selectionEnd: this.args.selectionEnd ?? 0, confirmed: false };
      void (async () => {
        const site = await selectedSiteStore.getSelectedSite();
        if (site !== null && (this.args.siteId === undefined || site.siteId === this.args.siteId)) {
          this.site = site;
        }
      })();
    })
    .onBackPressed(() => { this.pathStack.pop(this.latest); return true; })
  }
}

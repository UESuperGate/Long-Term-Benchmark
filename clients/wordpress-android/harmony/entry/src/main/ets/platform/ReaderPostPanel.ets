import { TEST_READER_DOM_TRACE } from '../core/ProductProfile';
import { NativeDrafts } from './NativeDrafts';
import { NativeReaderImages } from './ReaderImages';
import common from '@ohos.app.ability.common';
import webview from '@ohos.web.webview';
import { Runtime } from '../app/Runtime';
import { NativeCloudAccount } from './CloudAccount';
import { NativeReaderRenderer } from './ReaderRenderer';
import { nativeReaderResources } from './ReaderResources';
import { NativeReaderCookieLease } from './ReaderCookiePolicy';
import { readerImageResponse } from './ReaderImageResponse';
import { ReaderPostAddress, ReaderPostDocument, readerCanLikePost } from '../core/ReaderPost';
import { ReaderCommentDocument, ReaderLeveledComment, readerCommentLevels } from '../core/ReaderComments';
import { ReaderEngagement } from '../core/ReaderActions';
import { ReaderShellResources } from '../core/ReaderPresentation';
import { ReaderWebLoad } from '../core/ReaderWebLoad';
import { readerWebDocument } from './ReaderWebDocument';
import { readerMediaNetwork } from './ReaderMediaNetwork';
import { wordPressReaderHtml4Text } from '../core/vendor/WordPressReaderBody';

function htmlText(value:string):string{return value.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');}
@Component
export struct ReaderPostPanel {
  @Prop address:ReaderPostAddress={siteId:'',postId:''};
  @Prop authorName:string='';
  @Prop backLabel:string='Back to statistics';
  onBack:()=>void=()=>{};
  onSessionExpired:()=>void=()=>{};
  @State private post:ReaderPostDocument|null=null;
  @State private title:string='';
  @State private busy:boolean=false;
  @State private error:string='';
  @State private loaded:boolean=false;
  @State private dark:boolean=false;
  @State private engagement:ReaderEngagement={liked:false,likes:0,following:false,busyLike:false,busyFollow:false};
  @State private comments:ReaderCommentDocument[]=[];
  @State private commentsBusy:boolean=false;
  @State private commentsError:string='';
  @State private draft:string='';
  @State private replyTo:string='0';
  @State private replyToAuthor:string='';
  @State private allComments:boolean=false;
  private active:boolean=false;
  private operation:number=0;
  private account:string='';
  private renderer:NativeReaderRenderer=new NativeReaderRenderer();
  private images:NativeReaderImages|null=null;
  private controller:webview.WebviewController=new webview.WebviewController();
  private commentsController:webview.WebviewController=new webview.WebviewController();
  private html:string='';private commentsHtml:string='';
  private articleLoad:ReaderWebLoad=new ReaderWebLoad();
  private commentsLoad:ReaderWebLoad=new ReaderWebLoad();
  private cookieLease:NativeReaderCookieLease|null=null;
  private model():NativeCloudAccount {if(!Runtime.cloud)throw new Error('Cloud account is unavailable');return Runtime.cloud;}
  aboutToAppear():void{
    this.active=true;this.account=this.model().readerFeedHttp.accountKey();
    webview.WebviewController.initializeWebEngine();
    this.images=new NativeReaderImages(this.model().authentication,(url:string)=>webview.WebCookieManager.fetchCookieSync(url),readerMediaNetwork);
    this.cookieLease=new NativeReaderCookieLease();
    this.load();
  }
  aboutToDisappear():void{
    this.active=false;this.operation++;this.renderer.cancel();this.images?.cancel();
    this.model().reader.cancel();this.model().readerActions.cancel();this.model().readerComments.cancel();
    this.cookieLease?.close();this.cookieLease=null;
  }
  private current(id:number):boolean{return this.active&&id===this.operation;}
  private loadArticleDocument(document:string):void {
    // Match Android's null-base origin without exposing raw HTML to data-URL
    // fragment parsing. ArkWeb's documented Base64 input preserves the body.
    this.controller.loadData(readerWebDocument(document),'text/html','base64');
  }
  private loadCommentsDocument(document:string):void {
    this.commentsController.loadData(readerWebDocument(document),'text/html','base64');
  }
  private failed(message:string):void{
    if(!this.account.startsWith('guest:')&&this.model().authentication.snapshot().phase!=='authenticated'){this.onSessionExpired();return;}
    this.error=message;
  }
  private async resources():Promise<ReaderShellResources>{
    const context=getContext(this) as common.UIAbilityContext;
    const value=await nativeReaderResources(context);if(this.active)this.dark=value.dark;return value.shell;
  }
  private async display(post:ReaderPostDocument,id:number):Promise<void>{
    const resources=await this.resources();if(!this.current(id))return;
    const result=await this.renderer.render(post,resources);if(!this.current(id))return;
    this.model().readerFeedHttp.checkContext(this.account);
    if(TEST_READER_DOM_TRACE){
      const context=getContext(this) as common.UIAbilityContext;
      await new NativeDrafts(context.filesDir+'/reader-render.json').write(JSON.stringify({postContent:post.content,html:result.html,icuVersion:result.icuVersion}));
      if(!this.current(id))return;
    }
    this.html=result.html;this.loaded=false;this.title=result.title||'(Untitled)';this.post=post;
    this.model().readerActions.select(this.account,post);this.engagement=this.model().readerActions.snapshot();
    const document=this.articleLoad.update(this.html);
    if(document)this.loadArticleDocument(document);
  }
  private async load():Promise<void>{
    if(this.busy)return;const id=++this.operation;this.busy=true;this.error='';
    try{
      await this.model().readerComments.select(this.account,this.address);
      if(!this.current(id))return;this.updateComments();
      const cached=await this.model().reader.cached(this.account,this.address);
      if(cached){await this.display(cached,id);if(this.current(id))this.loadComments(false);}
      const post=await this.model().reader.fetch(this.account,this.address);
      if(!this.current(id))return;await this.display(post,id);
      if(!cached)this.loadComments(false);
    }catch(error){if(this.current(id))this.failed("Couldn't load this post. Try again.");}
    finally{if(this.current(id))this.busy=false;}
  }
  private async action(like:boolean):Promise<void>{
    if(this.busy||!this.post)return;const id=this.operation;this.error='';
    const actions=this.model().readerActions;
    const pending=like?actions.like(!this.engagement.liked):actions.follow(!this.engagement.following);
    this.engagement=actions.snapshot();
    try{await pending;if(!this.current(id))return;const state=actions.snapshot();
      await this.model().reader.updateEngagement(this.account,this.address,state.liked,state.likes,state.following);this.engagement=state;
    }catch(error){if(this.current(id)){this.engagement=actions.snapshot();this.failed('Could not update this post. Please try again.');}}
  }
  private updateComments():void{
    const stored=this.model().readerComments.snapshot();
    const levels=this.allComments?readerCommentLevels(stored):stored.filter((row:ReaderCommentDocument)=>row.parentId==='0').slice(0,1).map((comment:ReaderCommentDocument):ReaderLeveledComment=>({comment,level:0}));
    this.comments=levels.map((row:ReaderLeveledComment)=>row.comment);
    let content='<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"></head><body>';
    levels.forEach((item:ReaderLeveledComment)=>{
      const comment=item.comment;content+='<article style="padding-left:'+Math.min(2,item.level)*24+'px" id="comment-'+comment.id+'"><strong>'+htmlText(wordPressReaderHtml4Text(comment.rawAuthorName))+'</strong><div>'+comment.content+'</div>';
      if(comment.pending)content+='<p>Sending…</p>';
      else content+='<p><a href="wpreader://comment-like/'+comment.id+'">'+(comment.liked?'Unlike':'Like')+(comment.likes>0?' ('+comment.likes+')':'')+'</a> · <a href="wpreader://comment-reply/'+comment.id+'">Reply</a></p>';
      content+='</article>';
    });this.commentsHtml=content+'</body></html>';
    const document=this.commentsLoad.update(this.commentsHtml);
    if(document)this.loadCommentsDocument(document);
  }
  private async loadComments(next:boolean):Promise<void>{
    if(this.commentsBusy)return;const id=this.operation;this.commentsBusy=true;this.commentsError='';
    try{if(next)await this.model().readerComments.next();else await this.model().readerComments.fetch(1,!this.allComments);
      if(this.current(id))this.updateComments();
    }catch(error){if(this.current(id))this.commentsError="Couldn't load comments. Try again.";}
    finally{if(this.current(id))this.commentsBusy=false;}
  }
  private async submit():Promise<void>{
    if(this.busy||this.commentsBusy||!this.post?.commentsOpen||!this.draft)return;
    const id=this.operation;this.commentsBusy=true;this.commentsError='';
    const request=this.model().readerComments.submit(this.draft,this.replyTo,this.authorName);
    this.updateComments();
    try{await request;if(this.current(id)){this.draft='';this.replyTo='0';const cached=await this.model().reader.cached(this.account,this.address);if(this.current(id)&&cached)this.post=cached;this.updateComments();}}
    catch(error){if(this.current(id)){this.updateComments();this.commentsError='Could not send your comment. Please try again.';}}
    finally{if(this.current(id))this.commentsBusy=false;}
  }
  private async commentLink(url:string):Promise<void>{
    const match=/^wpreader:\/\/comment-(like|reply)\/([1-9]\d*)$/.exec(url);if(!match)return;
    if(this.model().authentication.snapshot().phase!=='authenticated'){this.onSessionExpired();return;}
    const comment=this.comments.find((value:ReaderCommentDocument)=>value.id===match[2]);if(!comment)return;
    if(match[1]==='reply'){this.replyTo=comment.id;this.replyToAuthor=wordPressReaderHtml4Text(comment.rawAuthorName);return;}
    if(this.commentsBusy)return;this.commentsBusy=true;
    const id=this.operation,pending=this.model().readerComments.like(comment.id,!comment.liked);this.updateComments();
    try{await pending;}catch(error){if(this.current(id))this.commentsError='Could not update this comment. Try again.';}
    finally{if(this.current(id)){this.updateComments();this.commentsBusy=false;}}
  }
  private async pageFinished():Promise<void>{
    if(!this.active||!this.html)return;
    try{
      const title=await this.controller.runJavaScript('document.title');
      if(!this.active||(title!=='"Reader Post"'&&title!=='Reader Post'))return;
      this.loaded=true;
      if(TEST_READER_DOM_TRACE){
        const value=await this.controller.runJavaScript('JSON.stringify({title:document.title,text:document.body.innerText,dir:document.documentElement.dir,firstParagraphColor:document.querySelector("p")?getComputedStyle(document.querySelector("p")).color:"",images:Array.from(document.images).map(image=>({src:image.src,complete:image.complete,width:image.naturalWidth,height:image.naturalHeight})),iframes:document.querySelectorAll("iframe").length})');
        const context=getContext(this) as common.UIAbilityContext;
        if(this.active)await new NativeDrafts(context.filesDir+'/reader-dom.json').write(value);
      }
    }catch(error){}
  }
  private image(url:string):WebResourceResponse|null{
    return readerImageResponse(this.images,this.post,url,()=>{
      if(!this.active)return false;
      try{this.model().readerFeedHttp.checkContext(this.account);return true;}catch(error){return false;}
    });
  }
  private external(url:string):void{
    const context=getContext(this) as common.UIAbilityContext;
    context.startAbility({action:'ohos.want.action.viewData',uri:url}).catch(()=>{this.error='Could not open this link.';});
  }
  build(){Column({space:12}){
    Button(this.backLabel).id('cloud-reader-back').onClick(()=>this.onBack())
    if(this.busy){Text('Loading post…').id('cloud-reader-loading')}
    if(this.error){Text(this.error).id('cloud-reader-error');Button('Try again').id('cloud-reader-retry').enabled(!this.busy).onClick(()=>this.load())}
    if(this.post){
      Text(this.title).fontSize(24).id('cloud-reader-title')
      Text(this.post.siteName).id('cloud-reader-site')
      Web({src:'about:blank',controller:this.controller}).id('cloud-reader-web').width('100%').height(480).backgroundColor(this.dark?'#121212':'#ffffff')
        .javaScriptAccess(true).domStorageAccess(false).fileAccess(false)
        .onControllerAttached(()=>this.articleLoad.attach())
        .onPageEnd(()=>{const document=this.articleLoad.pageEnd();
          if(document)this.loadArticleDocument(document);
          else if(this.articleLoad.documentDispatched())this.pageFinished();})
        // The Web API documents null as normal loading; its SDK callback declaration omits null.
        .onInterceptRequest((event)=>(event?this.image(event.request.getRequestUrl()):null)!)
        .onLoadIntercept((event)=>{if(!event||!event.data.isMainFrame())return false;const url=event.data.getRequestUrl();
          if(url.startsWith('about:')||url.startsWith('data:'))return false;this.external(url);return true;})
      if(this.loaded){Text('Article loaded').id('cloud-reader-loaded')}
      Row({space:8}){
        if(this.model().authentication.snapshot().phase==='authenticated'){
          if(readerCanLikePost(this.post)){Button((this.engagement.liked?'Unlike':'Like')+' ('+this.engagement.likes+')').id('cloud-reader-like').enabled(!this.busy&&!this.engagement.busyLike).onClick(()=>this.action(true))}
          Button(this.engagement.following?'Following':'Follow').id('cloud-reader-follow').enabled(!this.busy&&!this.engagement.busyFollow).onClick(()=>this.action(false))
        }else{Button('Sign in to like or follow').id('reader-sign-in').onClick(()=>this.onSessionExpired())}
        Button('Refresh post').id('cloud-reader-refresh').enabled(!this.busy&&!this.commentsBusy).onClick(()=>this.load())
      }
      Text('Comments ('+this.post.comments+')').fontSize(20).id('cloud-reader-comments-title')
      if(!this.allComments&&this.post.comments>0){Button('View all comments').id('cloud-reader-comments-all').enabled(!this.commentsBusy).onClick(()=>{this.allComments=true;this.updateComments();this.loadComments(false);})}
      if(this.allComments){Button('Back to article').id('cloud-reader-comments-collapse').onClick(()=>{this.allComments=false;this.updateComments();})}
      if(this.comments.length){Web({src:'about:blank',controller:this.commentsController}).id('cloud-reader-comments-web').width('100%').layoutMode(WebLayoutMode.FIT_CONTENT)
        .javaScriptAccess(false).domStorageAccess(false).fileAccess(false)
        .onControllerAttached(()=>this.commentsLoad.attach())
        .onPageEnd(()=>{const document=this.commentsLoad.pageEnd();if(document)this.loadCommentsDocument(document);})
        .onLoadIntercept((event)=>{if(!event||!event.data.isMainFrame())return false;const url=event.data.getRequestUrl();if(url.startsWith('about:')||url.startsWith('data:'))return false;
          if(url.startsWith('wpreader://comment-'))this.commentLink(url);else this.external(url);return true;})}
      if(this.commentsError){Text(this.commentsError).id('cloud-reader-comments-error')}
      Row({space:8}){
        Button('Refresh comments').id('cloud-reader-comments-refresh').enabled(!this.commentsBusy).onClick(()=>this.loadComments(false))
        if(this.allComments&&this.model().readerComments.canLoadMore(this.post.comments)){Button('More comments').id('cloud-reader-comments-more').enabled(!this.commentsBusy).onClick(()=>this.loadComments(true))}
      }
      if(this.post.commentsOpen&&this.model().authentication.snapshot().phase==='authenticated'){
        if(this.replyTo!=='0'){Text('Replying to '+this.replyToAuthor).id('cloud-reader-replying');Button('Cancel reply').onClick(()=>{this.replyTo='0';})}
        TextArea({text:this.draft,placeholder:'Write a comment…'}).id('cloud-reader-comment-input').onChange((value:string)=>{this.draft=value;})
        Button('Send comment').id('cloud-reader-comment-send').enabled(!this.busy&&!this.commentsBusy&&this.draft.length>0).onClick(()=>this.submit())
      }
    }
  }.width('100%')}
}

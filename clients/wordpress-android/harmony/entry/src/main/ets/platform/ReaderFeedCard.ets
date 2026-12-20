import { ReaderFeedPost } from '../core/ReaderFeedModel';

// Stable logical row identity, with an observed current document. ForEach
// reuses equal keys; a captured plain DTO would keep stale button/card values
// even after the parent replaces its array following a committed SQL write.
@Observed
export class NativeReaderFeedRow {
  key:string;
  post:ReaderFeedPost;
  constructor(post:ReaderFeedPost){this.key=post.blogId+'|'+post.postId;this.post=post;}
}

@Component
export struct ReaderFeedCard {
  @ObjectLink row:NativeReaderFeedRow;
  @Prop savedList:boolean=false;
  @Prop busy:boolean=false;
  @Prop gapKey:string='';
  onOpen:(post:ReaderFeedPost)=>void=()=>{};
  onBookmark:(post:ReaderFeedPost,bookmarked:boolean)=>void=()=>{};
  onGap:()=>void=()=>{};
  build(){Column({space:6}){
    if(this.savedList&&this.row.post.bookmarked===false){
      Text('Removed from saved posts').id('reader-unsaved-'+this.row.post.postId)
      Button('Undo').id('reader-undo-save-'+this.row.post.postId).enabled(!this.busy).onClick(()=>this.onBookmark(this.row.post,true))
    }else{
      Text(this.row.post.siteName).fontSize(13)
      Button(this.row.post.title||'(Untitled)').id('reader-post-'+this.row.post.blogId+'-'+this.row.post.postId).enabled(!this.busy).onClick(()=>this.onOpen(this.row.post))
      Text(this.row.post.authorName).fontSize(13)
      Text(this.row.post.excerpt).fontSize(15)
      Text(String(this.row.post.likes)+' likes · '+String(this.row.post.comments)+' comments').fontSize(13)
      Button(this.row.post.bookmarked?'Unsave':'Save for later').id('reader-save-'+this.row.post.blogId+'-'+this.row.post.postId).enabled(!this.busy).onClick(()=>this.onBookmark(this.row.post,!this.row.post.bookmarked))
      if(this.gapKey===this.row.key){Button('Load missing posts').id('reader-fill-gap').enabled(!this.busy).onClick(()=>this.onGap())}
    }
  }.width('100%').padding(12)}
}

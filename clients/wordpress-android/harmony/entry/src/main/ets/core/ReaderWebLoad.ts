// Controller attachment precedes Web's constructor-src navigation. Dispatch
// supplied HTML only after that initial page ends, so about:blank cannot replace
// the article. The exact source-rendered document remains unchanged.
export class ReaderWebLoad {
  private bound:boolean=false;
  private initialPageEnded:boolean=false;
  private html:string='';
  private revision:number=0;
  private dispatched:number=0;
  attach():void {this.bound=true;this.initialPageEnded=false;this.dispatched=0;}
  update(html:string):string {this.html=html;this.revision++;return this.pending();}
  pageEnd():string {if(!this.bound)return '';this.initialPageEnded=true;return this.pending();}
  documentDispatched():boolean {return this.bound&&this.initialPageEnded&&this.dispatched>0;}
  private pending():string {
    if(!this.bound||!this.initialPageEnded||!this.html||this.dispatched===this.revision)return '';
    this.dispatched=this.revision;return this.html;
  }
}

// A document owns its outstanding native requests. Cancellation invalidates
// future dispatches and releases every already dispatched request immediately.
export class RequestLifetime {
  private cancelled:boolean=false;
  private requests:(()=>void)[]=[];
  check():void {if(this.cancelled)throw new Error('The request lifetime ended');}
  attach(cancel:()=>void):()=>void {
    this.check();this.requests.push(cancel);
    return ()=>{this.requests=this.requests.filter((value:()=>void)=>value!==cancel);};
  }
  cancel():void {
    if(this.cancelled)return;this.cancelled=true;
    const requests=this.requests;this.requests=[];
    requests.forEach((cancel:()=>void)=>{try{cancel();}catch(error){}});
  }
}

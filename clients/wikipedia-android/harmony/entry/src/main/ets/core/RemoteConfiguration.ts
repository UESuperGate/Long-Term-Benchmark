import { StateStorage } from './WikiModel';

interface AndroidRemoteConfiguration { hybridSearchEnabled?:boolean|null; disableReadingListSync?:boolean; }
interface RemoteConfigurationPayload { androidv1?:AndroidRemoteConfiguration|null; }
interface CachedRemoteConfiguration { schema:number; fetchedAt:number; raw:string; }

// Preserve the complete vendor JSON. Consumers read their own versioned fields.
export class RemoteConfigurationStore {
  private state:CachedRemoteConfiguration={schema:1,fetchedAt:0,raw:'{}'};
  private payload:RemoteConfigurationPayload={};
  private refreshing:Promise<void>|null=null;
  constructor(private storage:StateStorage,private now:()=>number=()=>Date.now()){}
  private parse(raw:string):RemoteConfigurationPayload {
    const value=JSON.parse(raw) as RemoteConfigurationPayload;
    if(!value || typeof value!=='object' || Array.isArray(value))throw new Error('Invalid remote configuration');
    const android=value.androidv1;
    if(android!==undefined && android!==null){
      if(typeof android!=='object' || Array.isArray(android))throw new Error('Invalid Android remote configuration');
      if(android.hybridSearchEnabled!==undefined && android.hybridSearchEnabled!==null && typeof android.hybridSearchEnabled!=='boolean')throw new Error('Invalid hybrid search remote flag');
      if(android.disableReadingListSync!==undefined && typeof android.disableReadingListSync!=='boolean')throw new Error('Invalid reading-list remote flag');
    }
    return value;
  }
  async open():Promise<void> {
    try {
      const raw=await this.storage.read();if(!raw)return;
      const state=JSON.parse(raw) as CachedRemoteConfiguration;
      if(state.schema!==1 || !Number.isFinite(state.fetchedAt) || typeof state.raw!=='string')return;
      // A malformed JSON preference defaults its flags, without discarding a
      // valid independent six-hour refresh timestamp.
      this.state={schema:1,fetchedAt:state.fetchedAt,raw:'{}'};
      try{this.payload=this.parse(state.raw);this.state=state;}catch(error){this.payload={};}
    }catch(error){this.state={schema:1,fetchedAt:0,raw:'{}'};this.payload={};}
  }
  hybridEnabled():boolean {return this.payload.androidv1?.hybridSearchEnabled===true;}
  readingListSyncDisabled():boolean {return this.payload.androidv1?.disableReadingListSync===true;}
  raw():string {return this.state.raw;}
  async refreshIfDue(fetch:()=>Promise<string>,current:()=>boolean=()=>true):Promise<void> {
    if(this.refreshing)return this.refreshing;
    if(this.now()-this.state.fetchedAt<6*60*60*1000)return;
    this.refreshing=(async()=>{
      const raw=await fetch(),payload=this.parse(raw),state:CachedRemoteConfiguration={schema:1,fetchedAt:this.now(),raw};
      if(!current())return;
      await this.storage.write(JSON.stringify(state));if(current()){this.state=state;this.payload=payload;}
    })();
    try{await this.refreshing;}finally{this.refreshing=null;}
  }
}

// Kotlin Random(Long) XorWow -> nextInt(Int.MAX_VALUE).mod(3), used by
// frozen HybridSearchAbCTest through ABTest.assignGroup. Never a crypto RNG.
export function kotlinAbGroup(seed:number):number {
  if(!Number.isSafeInteger(seed))throw new Error('Invalid experiment seed');
  let x=seed|0,y=Math.floor(seed/4294967296)|0,z=0,w=0,v=~x,addend=(x<<10)^(y>>>4);
  const next=():number=>{
    let t=x^(x>>>2);x=y;y=z;z=w;w=v;t=t^(t<<1)^v^(v<<4);v=t;addend=(addend+362437)|0;return (t+addend)|0;
  };
  for(let i=0;i<64;i++)next();
  let value=next()>>>1;while(value===2147483647)value=next()>>>1;
  return value%3;
}
export class PersistentHybridAssignment {
  private group=-1;
  private opening:Promise<void>|null=null;
  constructor(private storage:StateStorage,private now:()=>number=()=>Date.now()){}
  async open():Promise<void> {
    if(this.group>=0)return;if(this.opening)return this.opening;
    this.opening=(async()=>{
      const raw=await this.storage.read();
      if(raw){const value=JSON.parse(raw) as Record<string,number>;const group=value['ab_test_apps_hybridsearch'];if(Number.isInteger(group) && group>=0 && group<3){this.group=group;return;}}
      const group=kotlinAbGroup(this.now());await this.storage.write(JSON.stringify({ab_test_apps_hybridsearch:group}));this.group=group;
    })();
    try{await this.opening;}finally{this.opening=null;}
  }
  name():string {return this.group===1?'lexicalsemantic':this.group===2?'semanticlexical':'control';}
}

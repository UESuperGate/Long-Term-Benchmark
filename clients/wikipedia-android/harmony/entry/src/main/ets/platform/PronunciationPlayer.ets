import media from '@ohos.multimedia.media';
import audio from '@ohos.multimedia.audio';
import { trustedResource, resolveResource } from '../core/Reader';

// The PCS pronunciation action uses the same play/stop behavior as AvPlayer.
// Each generation owns one native player; navigation and backgrounding cancel
// even an unfinished create/prepare operation before it can start playback.
export class PronunciationPlayer {
  state:string='idle';
  error:string='';
  position:number=0;
  private player:media.AVPlayer|null=null;
  private generation:number=0;
  private changed:()=>void;
  constructor(changed:()=>void){this.changed=changed;}
  private update(state:string):void {this.state=state;console.info('Wikipedia pronunciation state='+state);this.changed();}
  async stop():Promise<void> {
    this.generation++;const player=this.player;this.player=null;this.position=0;this.update('idle');
    if(player)await player.release();
  }
  private async failed(error:Error,generation:number):Promise<void> {
    if(generation!==this.generation)return;
    this.error=error.message;
    try{await this.stop();}catch(releaseError){console.warn('Pronunciation release: '+(releaseError as Error).message);}
    if(this.generation===generation+1)this.update('error');
  }
  async toggle(value:string):Promise<void> {
    if(['loading','playing'].includes(this.state)){await this.stop();return;}
    if(!value){await this.stop();return;}
    const url=resolveResource(value,'https://commons.wikimedia.org/');
    if(!trustedResource(url))throw new Error('Unsupported pronunciation audio source');
    const generation=this.generation+1;await this.stop();if(generation!==this.generation)return;
    this.error='';this.update('loading');
    try{
      const player=await media.createAVPlayer();
      if(generation!==this.generation){await player.release();return;}
      this.player=player;
      player.on('error',(error:Error)=>{this.failed(error,generation);});
      player.on('audioInterrupt',(event:audio.InterruptEvent)=>{
        if(generation!==this.generation)return;
        const forced=event.forceType===audio.InterruptForceType.INTERRUPT_FORCE;
        if(event.hintType===audio.InterruptHint.INTERRUPT_HINT_STOP){this.stop().catch((error:Error)=>console.warn(error.message));}
        else if(event.hintType===audio.InterruptHint.INTERRUPT_HINT_PAUSE){
          if(forced)this.update('paused');
          else player.pause().catch((error:Error)=>this.failed(error,generation));
        }else if(!forced && [audio.InterruptHint.INTERRUPT_HINT_DUCK,audio.InterruptHint.INTERRUPT_HINT_UNDUCK].includes(event.hintType)){
          try{player.setVolume(event.hintType===audio.InterruptHint.INTERRUPT_HINT_DUCK?0.2:1);}catch(error){this.failed(error as Error,generation);}
        }
        // A short pronunciation is restarted by another deliberate tap; a
        // focus-resume hint must not revive audio after background/navigation.
      });
      player.on('timeUpdate',(position:number)=>{if(generation===this.generation){if(this.position===0 && position>0)console.info('Wikipedia pronunciation position='+position);this.position=position;}});
      player.on('stateChange',(state:string)=>{
        if(generation!==this.generation)return;
        if(state==='initialized'){
          try{player.audioRendererInfo={usage:audio.StreamUsage.STREAM_USAGE_AUDIOBOOK,rendererFlags:0};player.prepare().catch((error:Error)=>this.failed(error,generation));}
          catch(error){this.failed(error as Error,generation);}
        }
        else if(state==='prepared'){
          try{player.audioInterruptMode=audio.InterruptMode.INDEPENDENT_MODE;player.play().catch((error:Error)=>this.failed(error,generation));}
          catch(error){this.failed(error as Error,generation);}
        }
        else if(state==='playing'||state==='paused')this.update(state);
        else if(state==='completed')this.stop().then(()=>{if(this.generation===generation+1)this.update('completed');}).catch((error:Error)=>{if(this.generation===generation+1){this.error=error.message;this.update('error');}});
      });
      player.url=url;
    }catch(error){await this.failed(error as Error,generation);}
  }
}

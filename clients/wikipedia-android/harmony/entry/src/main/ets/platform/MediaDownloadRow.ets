import { MediaJob } from './MediaDownloads';

// Keep each row and its controls mounted while byte counters change. Replacing
// a ForEach key on every progress callback can discard an in-flight tap.
@Observed
export class MediaJobView {
  id:string='';filename:string='';status:string='';received:number=0;total:number=0;error:string='';
  constructor(job:MediaJob){this.update(job);}
  update(job:MediaJob):void{this.id=job.id;this.filename=job.filename;this.status=job.status;this.received=job.received;this.total=job.total;this.error=job.error;}
}
@Component
export struct MediaDownloadRow {
  @ObjectLink job:MediaJobView;
  onSave:(id:string)=>void=()=>{};
  onControl:(id:string,action:string)=>void=()=>{};
  build(){
    Column({space:6}){
      Text(this.job.filename).fontSize(18)
      Text(this.job.status+' · '+(this.job.received/1048576).toFixed(1)+' / '+(this.job.total>0?(this.job.total/1048576).toFixed(1):'?')+' MiB').id('media-download-status-'+this.job.id)
      if(this.job.error){Text(this.job.error).fontColor('#b32424')}
      Row({space:8}){
        if(this.job.status==='ready'){Button('Save file').id('media-file-save-'+this.job.id).onClick(()=>this.onSave(this.job.id))}
        if(this.job.status==='downloading'||this.job.status==='waiting'){Button('Pause').id('media-file-pause-'+this.job.id).onClick(()=>this.onControl(this.job.id,'pause'))}
        if(this.job.status==='paused'){Button('Resume').id('media-file-resume-'+this.job.id).onClick(()=>this.onControl(this.job.id,'resume'))}
        if(this.job.status==='failed'||this.job.status==='cancelled'){Button('Retry').id('media-file-retry-'+this.job.id).onClick(()=>this.onControl(this.job.id,'retry'))}
        if(!['ready','failed','cancelled'].includes(this.job.status)){Button('Cancel').id('media-file-cancel-'+this.job.id).onClick(()=>this.onControl(this.job.id,'cancel'))}
      }
      Button('Remove download').id('media-file-remove-'+this.job.id).onClick(()=>this.onControl(this.job.id,'remove'))
    }.padding(12).width('100%')
  }
}

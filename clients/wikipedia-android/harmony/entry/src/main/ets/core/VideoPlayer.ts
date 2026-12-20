import { trustedResource } from './Reader';
import { escapeHtml, TimedTextTrack } from './WikiModel';

export interface VideoEvent {type:string;time:number;code:number;generation?:number;}
export function webVideo(url:string):boolean{return /\.(webm|og[gv])(?:[?#]|$)/i.test(url);}
export function trustedTimedText(url:string):boolean {
  // Commons/Wikipedia TimedText API only; never accept arbitrary remote captions.
  return /^https:\/\/(?:commons\.wikimedia\.org|[a-z0-9-]+\.wikipedia\.org)\/w\/api\.php\?(?:[^#]*&)?action=timedtext(?:&|$)/.test(url);
}
export function videoEvent(url:string):VideoEvent|null {
  const prefix='wikipedia-media://event/';if(!url.startsWith(prefix))return null;
  return videoMessage(decodeURIComponent(url.slice(prefix.length)));
}
export function videoMessage(text:string):VideoEvent {
  if(text.length>2048)throw new Error('Invalid media event');
  const value=JSON.parse(text) as VideoEvent;
  // Android GalleryItemFragment VideoView + MediaController expose play/pause,
  // position and seek. Captions code=1 means showing, 0 means disabled.
  if(!value || !['playing','paused','completed','position','seeked','error','captions'].includes(value.type) || !Number.isFinite(value.time) || value.time<0 || !Number.isInteger(value.code) || value.code<0 || value.code>4)throw new Error('Invalid media event');
  if(value.generation!==undefined && (!Number.isInteger(value.generation)||value.generation<0))throw new Error('Invalid media generation');
  return value;
}
export function videoSeekScript(seconds:number):string {
  if(!Number.isFinite(seconds))throw new Error('Invalid seek offset');
  // Relative seek matches MediaController scrubbing without requiring absolute duration in UI code.
  return `(function(){var v=document.getElementById('video');if(!v||!Number.isFinite(v.duration)||v.duration<=0)throw new Error('Video is not ready');var next=Math.max(0,Math.min(v.duration,v.currentTime+(${seconds})));v.currentTime=next;if(window.WikipediaMediaBridge)window.WikipediaMediaBridge.postMessage(JSON.stringify({type:'seeked',time:next,code:0}));})();`;
}
export function videoToggleFullscreenScript():string {
  return `(function(){var v=document.getElementById('video');if(!v)throw new Error('Video is not ready');if(document.fullscreenElement){document.exitFullscreen();}else if(v.requestFullscreen){v.requestFullscreen();}else if(v.webkitRequestFullscreen){v.webkitRequestFullscreen();}})();`;
}
export function videoCaptionsToggleScript(enabled:boolean):string {
  const mode=enabled?"'showing'":"'disabled'";
  return `(function(){var v=document.getElementById('video');if(!v||!v.textTracks)throw new Error('Captions unavailable');var mode=${mode};for(var i=0;i<v.textTracks.length;i++){v.textTracks[i].mode=mode;}if(window.WikipediaMediaBridge)window.WikipediaMediaBridge.postMessage(JSON.stringify({type:'captions',time:Number.isFinite(v.currentTime)?v.currentTime:0,code:${enabled?1:0}}));})();`;
}
function trackMarkup(tracks:TimedTextTrack[],preferredLanguage:string,captionsOn:boolean):string {
  const trusted=tracks.filter((track)=>trustedTimedText(track.src) && ['subtitles','captions'].includes(track.kind||'subtitles') && /^[a-z]{2,3}(?:-[A-Za-z0-9]+)*$/.test(track.srclang||'') && (track.label||'').length<=120);
  if(!trusted.length)return '';
  const preferred=trusted.find((track)=>track.srclang===preferredLanguage) || trusted.find((track)=>track.srclang==='en') || trusted[0];
  return trusted.map((track)=>{
    const kind=track.kind==='captions'?'captions':'subtitles';
    const selected=captionsOn && track.src===preferred.src?' default':'';
    return `<track kind="${kind}" src="${escapeHtml(track.src)}" srclang="${escapeHtml(track.srclang)}" label="${escapeHtml(track.label||track.srclang)}"${selected}>`;
  }).join('');
}
export function videoHtml(url:string,generation:number=0,tracks:TimedTextTrack[]=[],preferredLanguage:string='en',captionsOn:boolean=true):string {
  if(!trustedResource(url))throw new Error('Unsupported video source');
  if(!Number.isInteger(generation)||generation<0)throw new Error('Invalid media generation');
  if(!/^[a-z]{2,3}(?:-[A-Za-z0-9]+)*$/.test(preferredLanguage))throw new Error('Invalid caption language');
  const markup=trackMarkup(tracks,preferredLanguage,captionsOn);
  // This document contains only the selected trusted media URL and TimedText
  // tracks. It has no app credentials, storage, remote scripts or remote frames;
  // its native proxy accepts media events only.
  return `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; media-src https://*.wikimedia.org https://*.wikipedia.org; script-src 'nonce-wikimedia-player'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><style>html,body{margin:0;width:100%;height:100%;background:#000}video{width:100%;height:100%;object-fit:contain}::cue{background:rgba(0,0,0,.65);color:#fff;font-size:1.05rem;line-height:1.25}</style></head><body><video id="video" src="${escapeHtml(url)}" controls playsinline preload="metadata" controlslist="nodownload" crossorigin="anonymous">${markup}</video><script nonce="wikimedia-player">(function(){var v=document.getElementById('video'),last=-2,announced=false;function send(type,code){if(window.WikipediaMediaBridge)window.WikipediaMediaBridge.postMessage(JSON.stringify({type:type,time:Number.isFinite(v.currentTime)?v.currentTime:0,code:code||0,generation:${generation}}));}function announceCaptions(){if(!v.textTracks||!v.textTracks.length)return;var showing=false;for(var i=0;i<v.textTracks.length;i++){if(v.textTracks[i].mode==='showing')showing=true;}if(!announced||showing){announced=true;send('captions',showing?1:0);}}v.addEventListener('playing',function(){send('playing');});v.addEventListener('pause',function(){send('paused');});v.addEventListener('ended',function(){send('completed');});v.addEventListener('error',function(){send('error',v.error?v.error.code:0);});v.addEventListener('seeked',function(){send('seeked');});v.addEventListener('timeupdate',function(){if(v.currentTime>=last+2){last=v.currentTime;send('position');}});if(v.textTracks){v.textTracks.addEventListener('addtrack',announceCaptions);announceCaptions();setTimeout(announceCaptions,1500);}v.play().catch(function(){/* Native controls remain available if autoplay is denied. */});})();</script></body></html>`;
}

import { MediaItem, MediaDetails, MediaDerivative } from './WikiModel';
import { resolveResource, trustedResource } from './Reader';

// Matches MediaListItem.getImageUrl at the pinned Android version.
export function mediaImage(item: MediaItem, density: number = 1): string {
  let source = item.sources[0]?.src || ''; let lastScale = 1;
  item.sources.forEach((candidate) => { const scale = Number((candidate.scale || '').replace('x', '')); if (density >= scale && lastScale < scale) { lastScale = scale; source = candidate.src; } });
  const url = resolveResource(source, 'https://commons.wikimedia.org/'); return trustedResource(url) ? url : '';
}
export function imageTitle(url: string): string {
  try {
    const path = url.split('?')[0].split('/'); const index = path.includes('thumb') ? path.length - 2 : path.length - 1;
    return 'File:' + decodeURIComponent(path[index] || '').replace(/_/g, ' ');
  } catch (_) { return ''; }
}
export function fileIdentity(title:string):string{return title.replace(/^[^:]+:/,'').replace(/_/g,' ').trim();}
export interface GallerySelection {items:MediaItem[];index:number;}
// GalleryActivity retains an explicitly clicked lead/SVG even when the
// server's ordinary gallery list omits it; localized file namespaces match.
export function gallerySelection(items:MediaItem[],url:string):GallerySelection {
  if(!trustedResource(url))throw new Error('Unsupported gallery image source');
  const title=imageTitle(url),identity=fileIdentity(title),copy=items.slice();
  if(!identity)throw new Error('The gallery image title is missing');
  const index=copy.findIndex((item)=>fileIdentity(item.title)===identity);
  if(index>=0)return {items:copy,index};
  copy.unshift({title,type:'image',caption:'',showInGallery:true,sources:[{src:url,scale:'1x'}],section:0});
  return {items:copy,index:0};
}
// Mirrors pinned Android ImageInfo.getBestDerivativeForSize.
export function mediaVideo(details: MediaDetails, preferredWidth: number = 1280): string {
  let best: MediaDerivative | null = null;
  (details.derivatives || []).forEach((item) => {
    if (item.width > 0 && item.width < preferredWidth && !/ogg|ogv/.test(item.type) && (!best || item.width > best.width)) best = item;
  });
  const chosen = best as MediaDerivative | null;
  const url = resolveResource(chosen ? chosen.src : details.url, 'https://commons.wikimedia.org/');
  return trustedResource(url) ? url : '';
}

export interface MediaDownload {url:string;filename:string;}
// Download the original image/audio; video follows Android's selected derivative.
export function mediaDownload(details:MediaDetails,title:string):MediaDownload {
  const url=details.mime.startsWith('video/')?mediaVideo(details):resolveResource(details.url,'https://commons.wikimedia.org/');
  if(!trustedResource(url))throw new Error('Unsupported media download source');
  const filename=fileIdentity(title).replace(/[\\/\u0000-\u001f<>:"|?*']/g,'_').replace(/^\.+|[. ]+$/g,'').trim();
  if(!filename)throw new Error('The media filename is missing');
  return {url,filename};
}

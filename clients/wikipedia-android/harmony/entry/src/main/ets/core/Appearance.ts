import { Settings } from './WikiModel';

export interface ReaderAppearance { fontFamily?:string; dimImages?:boolean; collapseTables?:boolean; loadImages?:boolean; readingFocus?:boolean; preview?:boolean; }
export interface Palette { paper:string; background:string; primary:string; secondary:string; border:string; link:string; }
export function resolvedTheme(theme:string,systemDark:boolean):string {
  return theme==='system' ? (systemDark?'dark':'light') : ['light','dark','black','sepia'].includes(theme)?theme:'light';
}
export function darkTheme(theme:string):boolean {return theme==='dark'||theme==='black';}
// Colors and theme tags follow the pinned Android styles_{dark,black,sepia}.xml.
export function palette(theme:string):Palette {
  if(darkTheme(theme))return {paper:theme==='black'?'#000000':'#202122',background:theme==='black'?'#202122':'#27292D',primary:'#EAECF0',secondary:'#C8CCD1',border:theme==='black'?'#27292D':'#2E3136',link:'#6699FF'};
  if(theme==='sepia')return {paper:'#F8F1E3',background:'#F0E6D6',primary:'#202122',secondary:'#54595D',border:'#E1DAD1',link:'#3366CC'};
  return {paper:'#FFFFFF',background:'#F8F9FA',primary:'#202122',secondary:'#54595D',border:'#C8CCD1',link:'#3366CC'};
}
export function readerAppearance(settings:Settings,preview:boolean=false):ReaderAppearance {
  return {fontFamily:settings.fontFamily || 'sans-serif',dimImages:settings.dimImages!==false,collapseTables:settings.collapseTables!==false,loadImages:settings.loadImages!==false,readingFocus:settings.readingFocus===true,preview};
}
export function bodyFont(family:string):string {return family==='serif'?"'Linux Libertine',Georgia,Times,serif":'sans-serif';}

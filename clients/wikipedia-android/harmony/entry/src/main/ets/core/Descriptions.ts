import { PageSummary } from './WikiModel';

// Android r/50566 DescriptionEditUtil / DescriptionEditView / DescriptionEditViewModel.
export function localDescription(language:string):boolean {return language==='en'||language.startsWith('test');}
export function descriptionEditable(language:string,summary:PageSummary):boolean {
  // Android DescriptionEditUtil.isEditAllowed + EditHandler isArticle gate.
  if(summary.namespace!==0)return false;
  if(localDescription(language))return true;
  return !!summary.wikibaseItem&&summary.descriptionSource!=='local';
}
// Android GalleryActivity captionEditable: Commons-hosted File: pages use wbsetlabel.
export function commonsCaptionEditable(fileTitle:string,descriptionUrl:string=''):boolean {
  if(!/^File:/i.test(fileTitle.trim()))return false;
  if(!descriptionUrl)return true;
  return /(?:^|\.)commons\.wikimedia\.org\//i.test(descriptionUrl) || descriptionUrl.includes('/wiki/File:');
}
export interface DescriptionValidation {error:string;warning:string;}
export function validateDescription(value:string,language:string,caption:boolean=false):DescriptionValidation {
  // Android DescriptionEditView.validateText: empty clears the banner but remains invalid for publish.
  const text=value.trim(),lower=text.toLowerCase();
  if(!text)return {error:'Enter a description',warning:''};
  if(text.length<2)return {error:'Use at least two characters',warning:''};
  if(!caption&&(language==='cs'?/[,!?]$/:/[.,!?]$/).test(text))return {error:'Do not end the description with punctuation',warning:''};
  if(language==='en'&&text.length>90)return {error:'',warning:'English descriptions should usually be no longer than 90 characters'};
  const articles:Record<string,string[]>={en:['a','an','the'],de:['der','den','dem','des','das','die','ein','eine','einer','einen','einem','eines','keine','keinen','keiner'],es:['el','los','la','las','un','unos','una','unas'],fr:['le','la','les','un','une','des']};
  const first=lower.split(' ')[0];
  if(!caption&&((articles[language]||[]).includes(first)||(language==='fr'&&first.startsWith("l'"))))return {error:'',warning:'Descriptions usually begin without an article'};
  if(!caption&&language==='en'&&text[0]!==text[0].toUpperCase())return {error:'',warning:'English descriptions usually begin with an uppercase letter'};
  return {error:'',warning:''};
}
// Android DescriptionEditViewModel.TEMPLATE_PARSE_REGEX / updateDescriptionInArticle.
export function updateShortDescription(source:string,value:string):string {
  const pattern=/(\{\{[Ss]hort description\|(?:1=)?)([^}|]+)([^}]*\}\})/;
  return pattern.test(source)?source.replace(pattern,(_match:string,prefix:string,_old:string,suffix:string)=>prefix+value+suffix):'{{Short description|'+value+'}}\n'+source;
}
export interface DescriptionContext {text:string;revision:number;language:string;site:string;}
export interface DescriptionDraft {language:string;title:string;text:string;original:string;comment:string;modified:number;}

import { languageCodes } from './LanguageData';
// Pinned LanguageUtil.localeToWikiLanguageCode and AppLanguageLookUpTable Chinese rules.
export function localeWikiLanguage(tag:string):string {
  const parts=tag.replace(/_/g,'-').toLowerCase().split('-'),language=parts[0];
  if(language==='iw')return 'he';if(language==='in')return 'id';if(language==='ji')return 'yi';if(language==='yue')return 'zh-yue';
  if(language==='zh'){
    const country=parts.slice(1).find((part:string)=>['tw','hk','mo','sg','my','cn'].includes(part));
    if(country)return 'zh-'+country;
    return parts.includes('hans')?'zh-hans':'zh-hant';
  }
  return language;
}
export function suggestedLanguages(system:string[],keyboards:string[],fallback:string):string[] {
  const items:string[]=[],systemTags=system.length?system:[fallback];
  systemTags.forEach((tag:string)=>{const code=localeWikiLanguage(tag);if(code && !items.includes(code))items.push(code);});
  keyboards.forEach((tag:string)=>{
    const tags=tag.replace(/_/g,'-').toLowerCase()==='zh-cn'?[tag,'zh-TW']:[tag];
    tags.forEach((value:string)=>{const code=localeWikiLanguage(value);if(code && code!=='und' && !items.includes(code))items.push(code);});
  });
  const supported=items.slice(0,8).filter((code:string)=>languageCodes.includes(code));
  if(supported.length)return supported;
  const primary=localeWikiLanguage(fallback);return [languageCodes.includes(primary)?primary:'en'];
}

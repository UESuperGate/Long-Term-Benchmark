import i18n from '@ohos.i18n';
import inputMethod from '@ohos.inputMethod';
import InputMethodSubtype from '@ohos.InputMethodSubtype';
import { suggestedLanguages } from '../core/SuggestedLanguages';

export async function systemSuggestedLanguages():Promise<string[]> {
  let fallback='en',system:string[]=[],keyboards:string[]=[];
  try {fallback=i18n.System.getSystemLanguage();system=i18n.System.getPreferredLanguageList();}catch(error){console.warn('System language preferences unavailable');}
  try {
    const setting=inputMethod.getInputMethodSetting(),methods=await setting.getInputMethods(true);
    for(const method of methods){
      try {const subtypes=await setting.listInputMethodSubtype(method);subtypes.forEach((item:InputMethodSubtype)=>{if(item.locale)keyboards.push(item.locale);else if(item.language)keyboards.push(item.language);});}
      catch(error){console.warn('Keyboard language preferences unavailable');}
    }
  }catch(error){console.warn('Input method preferences unavailable');}
  return suggestedLanguages(system,keyboards,fallback);
}

import { WikipediaApp } from '../WikipediaApp';

export class LanguageUtil {
  static getSupportedLanguageCodes(list: string[]): string[] {
    const out: string[] = [];
    const state = WikipediaApp.getInstance().languageState;
    for (let i = 0; i < list.length; i++) {
      const code = list[i];
      const variants = state.getLanguageVariants(code);
      if (variants !== null) {
        for (let j = 0; j < variants.length; j++) {
          out.push(variants[j]);
        }
      } else {
        out.push(code);
      }
    }
    return out;
  }
}

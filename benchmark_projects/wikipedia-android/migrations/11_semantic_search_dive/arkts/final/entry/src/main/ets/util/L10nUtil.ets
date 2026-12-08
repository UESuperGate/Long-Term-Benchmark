const RTL_LANGS: string[] = [
  'ar', 'arc', 'arz', 'azb', 'bcc', 'bqi', 'ckb', 'dv', 'fa', 'glk', 'he', 'iw',
  'khw', 'ks', 'ku', 'lrc', 'mzn', 'nqo', 'pnb', 'ps', 'sd', 'ug', 'ur', 'yi'
];

export class L10nUtil {
  static isLangRTL(lang: string): boolean {
    return RTL_LANGS.includes(lang.toLowerCase());
  }
}

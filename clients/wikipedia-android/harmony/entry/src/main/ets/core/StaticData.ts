// Ported from org.wikipedia.staticdata.*
// (r/50566-r-2026-02-04 / 6a085362ecf74ff69a3abf689038ba2882976c07).

function normalizeCode(lang: string): string {
  const clean = lang.trim().toLowerCase();
  if (!clean) {
    return 'en';
  }
  if (clean === 'zh-hans' || clean === 'zh-cn' || clean === 'zh-sg' || clean === 'zh-my') {
    return 'zh';
  }
  if (clean === 'zh-hant' || clean === 'zh-tw' || clean === 'zh-hk' || clean === 'zh-mo') {
    return 'zh';
  }
  if (clean === 'nb') {
    return 'no';
  }
  return clean;
}

function lookupWithFallback(table: Record<string, string>, lang: string, defaultKey: string = 'en'): string {
  const code = normalizeCode(lang);
  if (Object.prototype.hasOwnProperty.call(table, code)) {
    return table[code];
  }
  const base = code.split('-')[0];
  if (base && Object.prototype.hasOwnProperty.call(table, base)) {
    return table[base];
  }
  return table[defaultKey] || 'Main Page';
}

const MAIN_PAGE_NAMES: Record<string, string> = {
  en: 'Main Page',
  zh: 'Wikipedia:首页',
  ja: 'メインページ',
  ko: '위키백과:대문',
  de: 'Wikipedia:Hauptseite',
  fr: 'Wikipédia:Accueil principal',
  es: 'Wikipedia:Portada',
  ru: 'Заглавная страница',
  ar: 'الصفحة الرئيسة',
  pt: 'Wikipédia:Página principal',
  it: 'Pagina principale',
  nl: 'Hoofdpagina',
  pl: 'Wikipedia:Strona główna',
  vi: 'Trang Chính',
  uk: 'Головна сторінка',
  hi: 'मुखपृष्ठ',
  id: 'Halaman Utama',
  tr: 'Anasayfa',
  simple: 'Main Page',
  test: 'Main Page',
};

const SPECIAL_ALIASES: Record<string, string> = {
  en: 'Special',
  zh: 'Special',
  ja: '特別',
  ko: '특수',
  de: 'Spezial',
  fr: 'Spécial',
  es: 'Especial',
  ru: 'Служебная',
  ar: 'خاص',
  pt: 'Especial',
  it: 'Speciale',
  nl: 'Speciaal',
  pl: 'Specjalna',
  vi: 'Đặc biệt',
  uk: 'Спеціальна',
};

const FILE_ALIASES: Record<string, string> = {
  en: 'File',
  zh: 'File',
  ja: 'ファイル',
  ko: '파일',
  de: 'Datei',
  fr: 'Fichier',
  es: 'Archivo',
  ru: 'Файл',
  ar: 'ملف',
  pt: 'Ficheiro',
  it: 'File',
  nl: 'Bestand',
  pl: 'Plik',
  vi: 'Tập tin',
  uk: 'Файл',
};

const TALK_ALIASES: Record<string, string> = {
  en: 'Talk',
  zh: 'Talk',
  ja: 'ノート',
  ko: '토론',
  de: 'Diskussion',
  fr: 'Discussion',
  es: 'Discusión',
  ru: 'Обсуждение',
  ar: 'نقاش',
  pt: 'Discussão',
  it: 'Discussione',
  nl: 'Overleg',
  pl: 'Dyskusja',
  vi: 'Thảo luận',
  uk: 'Обговорення',
};

const USER_ALIASES: Record<string, string> = {
  en: 'User',
  zh: 'User',
  ja: '利用者',
  ko: '사용자',
  de: 'Benutzer',
  fr: 'Utilisateur',
  es: 'Usuario',
  ru: 'Участник',
  ar: 'مستخدم',
  pt: 'Usuário',
  it: 'Utente',
  nl: 'Gebruiker',
  pl: 'Wikipedysta',
  vi: 'Thành viên',
  uk: 'Користувач',
};

const USER_TALK_ALIASES: Record<string, string> = {
  en: 'User talk',
  zh: 'User talk',
  ja: '利用者‐会話',
  ko: '사용자토론',
  de: 'Benutzer Diskussion',
  fr: 'Discussion utilisateur',
  es: 'Usuario discusión',
  ru: 'Обсуждение участника',
  ar: 'نقاش المستخدم',
  pt: 'Usuário Discussão',
  it: 'Discussioni utente',
  nl: 'Overleg gebruiker',
  pl: 'Dyskusja wikipedysty',
  vi: 'Thảo luận Thành viên',
  uk: 'Обговорення користувача',
};

const CONTRIBUTIONS_NAMES: Record<string, string> = {
  en: 'Special:Contributions',
  zh: 'Special:用户贡献',
  ja: '特別:投稿記録',
  ko: '특수:기여',
  de: 'Spezial:Beiträge',
  fr: 'Spécial:Contributions',
  es: 'Especial:Contribuciones',
  ru: 'Служебная:Вклад',
  ar: 'خاص:مساهمات',
  pt: 'Especial:Contribuições',
  it: 'Speciale:Contributi',
  nl: 'Speciaal:Bijdragen',
  pl: 'Specjalna:Wkład',
  vi: 'Đặc biệt:Đóng góp',
  uk: 'Спеціальна:Внесок',
};

export class MainPageNameData {
  static valueFor(lang: string): string {
    return lookupWithFallback(MAIN_PAGE_NAMES, lang);
  }
}

export class SpecialAliasData {
  static valueFor(lang: string): string {
    return lookupWithFallback(SPECIAL_ALIASES, lang);
  }
}

export class FileAliasData {
  static valueFor(lang: string): string {
    return lookupWithFallback(FILE_ALIASES, lang);
  }
}

export class TalkAliasData {
  static valueFor(lang: string): string {
    return lookupWithFallback(TALK_ALIASES, lang);
  }
}

export class UserAliasData {
  static valueFor(lang: string): string {
    return lookupWithFallback(USER_ALIASES, lang);
  }
}

export class UserTalkAliasData {
  static valueFor(lang: string): string {
    return lookupWithFallback(USER_TALK_ALIASES, lang);
  }
}

export class ContributionsNameData {
  static valueFor(lang: string): string {
    return lookupWithFallback(CONTRIBUTIONS_NAMES, lang);
  }
}

export function isMainPageTitle(title: string, lang: string): boolean {
  const clean = title.replace(/_/g, ' ').trim();
  return clean === MainPageNameData.valueFor(lang) || clean === MAIN_PAGE_NAMES['en'];
}

import { languageHost, validLanguage } from './WikiModel';

// Empty in production. Integration candidates may explicitly bind the exact
// WikiSite identities already compiled into the two controlled Android APKs.
// This changes neither the service's stored project nor its response by client.
export const READING_LIST_PROJECT_ORIGIN_OVERRIDES: Record<string,string> = {};

function origins(): Record<string,string> {
  const value=READING_LIST_PROJECT_ORIGIN_OVERRIDES;
  Object.keys(value).forEach((language)=>{
    if(language==='en' && value[language]==='http://localhost')return;
    if(language==='fr' && value[language]==='http://localhost:81')return;
    throw new Error('Reading-list integration project must match the frozen localhost WikiSite');
  });
  return value;
}

export function readingListProjectOrigin(language:string):string {
  const code=validLanguage(language), configured=origins();
  return configured[code] || 'https://'+languageHost(code)+'.wikipedia.org';
}

export function readingListProjectLanguage(project:string):string {
  const configured=origins();
  for(const language of Object.keys(configured))if(configured[language]===project)return language;
  const match=/^https:\/\/([a-z0-9-]+)\.wikipedia\.org\/?$/.exec(project);
  if(match){
    const language=validLanguage(match[1]);
    // A configured WikiSite is one identity, not an alias that merges a public
    // wiki and the controlled local wiki into the same saved article.
    if(!configured[language])return language;
  }
  throw new Error('Unsupported reading-list project: '+project);
}

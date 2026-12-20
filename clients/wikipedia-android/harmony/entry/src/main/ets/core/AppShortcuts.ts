export type AppShortcut = 'search'|'continue'|'random'|'places';
export function appShortcut(value:string):AppShortcut|null {
  if(value==='search'||value==='continue'||value==='random'||value==='places')return value;
  return null;
}

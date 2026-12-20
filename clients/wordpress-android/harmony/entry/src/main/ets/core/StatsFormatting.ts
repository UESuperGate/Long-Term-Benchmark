// StatsDateUtils uses the system locale and 12/24-hour preference. UTC here
// keeps the supplied civil hour independent from the device's time zone.
export function statsPopularHour(hour:number,locale:string,use24Hours:boolean):string {
  const date=new Date(Date.UTC(2026,0,5,0));date.setUTCHours(hour,0,0,0);
  const options:Intl.DateTimeFormatOptions={hour:use24Hours?'2-digit':'numeric',minute:'2-digit',timeZone:'UTC',hourCycle:use24Hours?'h23':'h12'};
  return new Intl.DateTimeFormat(locale,options).format(date);
}
export function statsPopularDay(day:number,locale:string):string {
  if(!Number.isInteger(day)||day<0||day>6)return '';
  const text=new Intl.DateTimeFormat(locale,{weekday:'long',timeZone:'UTC'}).format(new Date(Date.UTC(2026,0,5+day)));
  // Original getWeekDay ends with Kotlin capitalize(locale), rather than the
  // raw localized weekday. Titlecase differs from uppercase for digraphs and
  // Georgian Mkhedruli; preserve those original Character.titlecase semantics.
  const first=text.slice(0,1),code=first.charCodeAt(0);
  if(first.toLocaleLowerCase(locale)!==first||(code>=0x10d0&&code<=0x10ff))return text;
  const titlecase:Record<string,string>={'\u01c6':'\u01c5','\u01c9':'\u01c8','\u01cc':'\u01cb','\u01f3':'\u01f2'};
  return (titlecase[first]||first.toLocaleUpperCase(locale))+text.slice(1);
}
export function statsPopularPercent(percent:number,locale:string):string {
  // MostPopularInsightsUseCase rounds to an integer before PercentFormatter.
  return new Intl.NumberFormat(locale,{style:'percent',maximumFractionDigits:0}).format(Math.round(percent)/100);
}

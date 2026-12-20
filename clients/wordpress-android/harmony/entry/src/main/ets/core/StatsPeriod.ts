import { StatsGranularity } from './WordPressStatsAndPlans';

export interface StatsPeriodRange {start:string;end:string;}
function calendarDate(year:number,month:number,day:number):Date|null {
  const date=new Date(0);date.setUTCFullYear(year,month-1,day);date.setUTCHours(0,0,0,0);
  return date.getUTCFullYear()===year&&date.getUTCMonth()===month-1&&date.getUTCDate()===day?date:null;
}
function iso(date:Date):string {return date.toISOString().slice(0,10);}

// StatsDateFormatter.parseStatsDate: weeks encode a calendar date as
// yyyy'W'MM'W'dd; years still carry yyyy-MM-dd, not a bare year or ISO week.
export function statsPeriodRange(granularity:StatsGranularity,period:string):StatsPeriodRange|null {
  const pattern=granularity==='WEEKS'?/^(\d{4})W(\d{2})W(\d{2})$/:
    granularity==='MONTHS'?/^(\d{4})-(\d{2})$/:/^(\d{4})-(\d{2})-(\d{2})$/;
  const parts=pattern.exec(period);if(!parts)return null;
  const year=Number(parts[1]),month=Number(parts[2]),day=granularity==='MONTHS'?1:Number(parts[3]);
  const date=calendarDate(year,month,day);if(!date)return null;
  if(granularity==='WEEKS'){
    const start=new Date(date.getTime());start.setUTCDate(start.getUTCDate()-(start.getUTCDay()+6)%7);
    const end=new Date(start.getTime());end.setUTCDate(end.getUTCDate()+6);return {start:iso(start),end:iso(end)};
  }
  if(granularity==='MONTHS'){
    const end=new Date(date.getTime());end.setUTCMonth(end.getUTCMonth()+1);end.setUTCDate(0);return {start:iso(date),end:iso(end)};
  }
  if(granularity==='YEARS'){
    const start=calendarDate(year,1,1),end=calendarDate(year,12,31);return start&&end?{start:iso(start),end:iso(end)}:null;
  }
  return {start:iso(date),end:iso(date)};
}
export function statsPeriodLabel(granularity:StatsGranularity,period:string):string {
  const range=statsPeriodRange(granularity,period);if(!range)return '';
  if(granularity==='WEEKS')return range.start+' – '+range.end;
  if(granularity==='MONTHS')return range.start.slice(0,7);
  if(granularity==='YEARS')return range.start.slice(0,4);
  return range.start;
}

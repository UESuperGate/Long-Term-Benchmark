import i18n from '@ohos.i18n';
import { statsPopularHour, statsPopularDay, statsPopularPercent } from '../core/StatsFormatting';

export function nativeStatsPopularHour(hour:number):string {
  return statsPopularHour(hour,i18n.System.getSystemLocale(),i18n.System.is24HourClock());
}
export function nativeStatsPopularDay(day:number):string {return statsPopularDay(day,i18n.System.getSystemLocale());}
export function nativeStatsPopularPercent(percent:number):string {return statsPopularPercent(percent,i18n.System.getSystemLocale());}

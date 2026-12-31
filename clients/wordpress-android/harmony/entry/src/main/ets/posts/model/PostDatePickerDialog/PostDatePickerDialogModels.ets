// PostDatePickerDialogFragment.kt — calendar field seeds from PublishSettingsViewModel year/month/day
export class PostDatePickerInitialDate {
  year: number = 0;
  month: number = 0;
  day: number = 1;

  constructor(year: number, month: number, day: number) {
    this.year = year;
    this.month = month;
    this.day = day;
  }
}
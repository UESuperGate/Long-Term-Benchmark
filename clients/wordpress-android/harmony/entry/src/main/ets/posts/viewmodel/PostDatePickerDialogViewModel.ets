import { PostDatePickerInitialDate } from '../model/PostDatePickerDialog/PostDatePickerDialogModels';

// PostDatePickerDialogFragment.kt + DatePickerDialog state (year / month / day wheel)
@ObservedV2
export class PostDatePickerDialogViewModel {
  @Trace pickYear: number = 0;
  @Trace pickMonth: number = 0;
  @Trace pickDay: number = 1;
  private pickerStart: Date = new Date(1970, 0, 1);
  private pickerEnd: Date = new Date(2100, 11, 31);

  start(initial: PostDatePickerInitialDate): void {
    if (initial.year > 0) {
      this.pickYear = initial.year;
      this.pickMonth = initial.month;
      this.pickDay = initial.day;
      return;
    }
    this.seedFromLocale();
  }

  seedFromLocale(): void {
    const now: Date = new Date();
    this.pickYear = now.getFullYear();
    this.pickMonth = now.getMonth();
    this.pickDay = now.getDate();
  }

  updateFromDate(value: Date): void {
    this.pickYear = value.getFullYear();
    this.pickMonth = value.getMonth();
    this.pickDay = value.getDate();
  }

  selectedDate(): Date {
    return new Date(this.pickYear, this.pickMonth, this.pickDay);
  }

  /** PublishSettingsViewModel.kt:88 — pick "now" uses current locale time. */
  selectNow(): void {
    const now: Date = new Date();
    this.updateFromDate(now);
  }

  isFutureDate(reference: Date = new Date()): boolean {
    const selected = this.selectedDate();
    return selected.getTime() > reference.getTime() + 6000;
  }

  getStartDate(): Date {
    return this.pickerStart;
  }

  getEndDate(): Date {
    return this.pickerEnd;
  }
}
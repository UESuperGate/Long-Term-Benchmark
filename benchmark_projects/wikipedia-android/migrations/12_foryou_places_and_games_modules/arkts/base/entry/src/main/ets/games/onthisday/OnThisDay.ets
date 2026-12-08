import { OnThisDayEventModel, OnThisDayPageModel } from '../../sdk/Sdk';

export class OnThisDayEvent {
  readonly text: string;
  readonly year: number;
  readonly pages: OnThisDayPageModel[];

  constructor(text: string = '', year: number = 0, pages: OnThisDayPageModel[] = []) {
    this.text = text;
    this.year = year;
    this.pages = pages;
  }

  static fromModel(model: OnThisDayEventModel): OnThisDayEvent {
    return new OnThisDayEvent(model.text, model.year, model.pages);
  }
}

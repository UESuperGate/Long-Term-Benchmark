import { Task } from '../sdk/Sdk';
import { WikipediaApp } from '../WikipediaApp';

export class SnackbarBuilder {
  private message: string;
  private actionLabel: string | null = null;
  private onAction: Task | null = null;

  constructor(message: string) {
    this.message = message;
  }

  setAction(label: string, action: Task): SnackbarBuilder {
    this.actionLabel = label;
    this.onAction = action;
    return this;
  }

  show(): void {
    WikipediaApp.getInstance().ui.showMessage(this.message, this.actionLabel, this.onAction);
  }
}

export class FeedbackUtil {
  static makeSnackbar(message: string): SnackbarBuilder {
    return new SnackbarBuilder(message);
  }
}

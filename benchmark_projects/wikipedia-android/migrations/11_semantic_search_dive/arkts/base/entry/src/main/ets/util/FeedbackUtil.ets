import { WikipediaApp } from '../WikipediaApp';
import { Task } from '../sdk/Sdk';

export class FeedbackUtil {
  static showMessage(message: string, actionLabel: string | null = null, onAction: Task | null = null): void {
    WikipediaApp.instance().ui.showMessage(message, actionLabel, onAction);
  }
}

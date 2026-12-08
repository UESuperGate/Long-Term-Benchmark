/* Port of util/FeedbackUtil.kt (r/50600): snackbars by string resource key. */
import { WikipediaApp } from '../WikipediaApp';

export class FeedbackUtil {
  static showMessage(message: string): void {
    WikipediaApp.instance().ui.showMessage(message);
  }
}

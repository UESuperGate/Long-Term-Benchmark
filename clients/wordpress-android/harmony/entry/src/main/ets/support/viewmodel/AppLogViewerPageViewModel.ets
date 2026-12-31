import { common } from '@kit.AbilityKit';
import { AppLog } from '../logging/AppLog';

@ObservedV2
export class AppLogViewerPageViewModel {
  @Trace entries: string[] = []
  @Trace ready: boolean = false

  async load(context: common.Context): Promise<void> {
    await AppLog.ensureHeaders(context);
    this.entries = AppLog.toHtmlList();
    this.ready = true;
  }

  plainText(): string {
    return AppLog.toPlainText();
  }

  lineNumber(index: number): string {
    const lineNum = index - AppLog.HEADER_LINE_COUNT + 1;
    if (lineNum > 0) {
      return lineNum.toString().padStart(2, '0');
    }
    return '';
  }
}
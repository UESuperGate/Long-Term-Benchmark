import { TestKitchenAdapter } from './testkitchen/TestKitchenAdapter';
import { PrefsIoUtil } from '../settings/Prefs';

export abstract class ABTest {
  static readonly GROUP_SIZE_2: number = 2;
  static readonly GROUP_SIZE_3: number = 3;
  static readonly GROUP_1: number = 0;
  static readonly GROUP_2: number = 1;
  static readonly GROUP_3: number = 2;

  private static readonly AB_TEST_KEY_PREFIX: string = 'ab_test_';
  private static readonly AB_TEST_EXPOSURE_SENT_PREFIX: string = 'ab_test_exposure_sent_';
  private static readonly AB_TEST_EXPOSURE_SENT_MAX_TIMES: number = 3;

  readonly name: string;
  readonly groupCount: number;
  readonly preferenceKey: string;
  readonly exposureEventSentKey: string;
  protected testGroup: number = -1;

  constructor(abTestName: string, abTestGroupCount: number) {
    this.name = abTestName;
    this.groupCount = abTestGroupCount;
    this.preferenceKey = ABTest.AB_TEST_KEY_PREFIX + abTestName;
    this.exposureEventSentKey = ABTest.AB_TEST_EXPOSURE_SENT_PREFIX + abTestName;
  }

  group(): number {
    this.testGroup = PrefsIoUtil.getInt(this.preferenceKey, -1);
    if (this.testGroup === -1) {
      this.assignGroup();
      PrefsIoUtil.setInt(this.preferenceKey, this.testGroup);
    }
    return this.testGroup;
  }

  protected assignGroup(): void {
    this.testGroup = Math.floor(Math.random() * this.groupCount);
  }

  abstract getGroupName(): string;

  shouldInstrument(): boolean {
    return true;
  }

  maybeSendExposureEvent(): void {
    const sentCount = PrefsIoUtil.getInt(this.exposureEventSentKey, 0);
    if (sentCount < ABTest.AB_TEST_EXPOSURE_SENT_MAX_TIMES) {
      TestKitchenAdapter.submitExperimentExposure(this);
      PrefsIoUtil.setInt(this.exposureEventSentKey, sentCount + 1);
    }
  }
}

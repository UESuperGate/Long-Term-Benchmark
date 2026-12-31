export class ClockSkewDetector {
  private static detected: boolean = false;

  static isDetected(): boolean {
    return ClockSkewDetector.detected;
  }

  static setDetected(value: boolean): void {
    ClockSkewDetector.detected = value;
  }
}
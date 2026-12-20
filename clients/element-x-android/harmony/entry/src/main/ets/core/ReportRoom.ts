/**
 * Version-gated Report Room module (`12_report_room`).
 */

export class ReportRoomStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const reason = given.reason ?? '';
    const reportAction = given.reportAction || 'uninitialized';
    this.state = {
      roomId: given.roomId || '',
      reason,
      leaveRoom: Boolean(given.leaveRoom),
      reportAction,
      canReport: String(reason).trim().length > 0,
      submitEnabled: String(reason).trim().length > 0,
      reportCalls: Number(given.reportCalls || 0),
      leaveCalls: Number(given.leaveCalls || 0),
      reportReason: '',
      retryEnabled: false,
      retryShouldReport: reportAction !== 'leave_failed',
      effects: [] as string[],
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Report room workflow is absent in baseline Element X');
    }
  }

  private executeReportAndOptionalLeave(): void {
    const reportRes = this.given.reportResult || 'success';
    this.state.reportCalls += 1;
    this.state.reportReason = this.state.reason;

    if (reportRes === 'failure') {
      this.state.reportAction = 'report_failed';
      this.state.retryEnabled = true;
      this.state.retryShouldReport = true;
      return;
    }

    this.state.effects.push('report_room');
    if (!this.state.leaveRoom) {
      this.state.reportAction = 'success';
      this.state.retryShouldReport = false;
      return;
    }

    this.executeLeave();
  }

  private executeLeave(): void {
    const leaveRes = this.given.leaveResult || 'success';
    this.state.leaveCalls += 1;
    if (leaveRes === 'failure') {
      this.state.reportAction = 'leave_failed';
      this.state.retryEnabled = true;
      this.state.retryShouldReport = false;
      return;
    }
    this.state.effects.push('leave_room');
    this.state.reportAction = 'success';
    this.state.retryEnabled = false;
    this.state.retryShouldReport = false;
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effects = [];

    switch (event.name) {
      case 'open_report_room': {
        this.state.reason = '';
        this.state.leaveRoom = false;
        this.state.reportAction = 'uninitialized';
        this.state.canReport = false;
        this.state.submitEnabled = false;
        break;
      }

      case 'update_reason': {
        this.state.reason = String(event.reason ?? '');
        const valid = this.state.reason.trim().length > 0;
        this.state.canReport = valid;
        this.state.submitEnabled = valid;
        break;
      }

      case 'toggle_leave_room': {
        this.state.leaveRoom = !this.state.leaveRoom;
        break;
      }

      case 'render_report_form': {
        const valid = String(this.state.reason).trim().length > 0;
        this.state.canReport = valid;
        this.state.submitEnabled = valid;
        break;
      }

      case 'report': {
        this.executeReportAndOptionalLeave();
        break;
      }

      case 'retry': {
        if (this.state.reportAction === 'leave_failed') {
          this.state.retryShouldReport = false;
          this.executeLeave();
        } else {
          this.executeReportAndOptionalLeave();
        }
        break;
      }

      case 'clear_report_action': {
        this.state.reportAction = 'uninitialized';
        const valid = String(this.state.reason).trim().length > 0;
        this.state.canReport = valid;
        this.state.submitEnabled = valid;
        break;
      }

      default:
        throw new Error(`Unsupported ReportRoom event: ${event.name}`);
    }

    return this.snapshot();
  }
}

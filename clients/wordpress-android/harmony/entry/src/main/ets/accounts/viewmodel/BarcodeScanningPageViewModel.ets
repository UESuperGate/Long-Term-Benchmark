import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { BusinessError } from '@kit.BasicServicesKit';

export type BarcodeScanPageStatus =
  'permission_unknown' | 'scanning' | 'rationale' | 'settings' | 'done';

export interface BarcodeScanResultPayload {
  status: string;
  rawValue: string;
  format: string;
  errorType: string;
}

const CAMERA_PERMISSION: Permissions = 'ohos.permission.CAMERA';

const SCAN_TIMEOUT_MS: number = 15000;

@ObservedV2
export class BarcodeScanningPageViewModel {
  @Trace pageStatus: BarcodeScanPageStatus = 'permission_unknown';
  @Trace dialogVisible: boolean = false;
  @Trace scanStartMs: number = 0;
  lastResult: BarcodeScanResultPayload | undefined = undefined;

  async onPageReady(context: common.UIAbilityContext): Promise<void> {
    await this.ensureCameraAndScan(context);
  }

  async onGrantPressed(context: common.UIAbilityContext): Promise<void> {
    this.dialogVisible = false;
    await this.ensureCameraAndScan(context);
  }

  onCancelPressed(): void {
    this.lastResult = { status: 'Exit', rawValue: '', format: '', errorType: '' };
    this.pageStatus = 'done';
  }

  onNavigateUp(): void {
    this.lastResult = { status: 'NavigateUp', rawValue: '', format: '', errorType: '' };
    this.pageStatus = 'done';
  }

  async openAppSettings(context: common.UIAbilityContext): Promise<void> {
    const bundle = context.applicationInfo.name;
    const parameters: Record<string, Object> = {} as Record<string, Object>;
    parameters.pushParams = bundle;
    context.startAbility({
      uri: `application_info_entry://${bundle}`,
      parameters: parameters
    }).catch(() => { /* fallback handled by host */ });
    this.onCancelPressed();
  }

  private async ensureCameraAndScan(context: common.UIAbilityContext): Promise<void> {
    const atManager = abilityAccessCtrl.createAtManager();
    const tokenId = context.applicationInfo.accessTokenId;
    let grantStatus = await atManager.checkAccessToken(tokenId, CAMERA_PERMISSION);
    if (grantStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
      await this.runScanKit(context);
      return;
    }
    const req = await atManager.requestPermissionsFromUser(context, [CAMERA_PERMISSION]);
    grantStatus = req.authResults[0];
    if (grantStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
      await this.runScanKit(context);
      return;
    }
    this.pageStatus = 'rationale';
    this.dialogVisible = true;
  }

  private async runScanKit(context: common.UIAbilityContext): Promise<void> {
    this.pageStatus = 'scanning';
    this.scanStartMs = Date.now();
    try {
      const result = await scanBarcode.startScanForResult(context, {
        scanTypes: [scanCore.ScanType.QR_CODE, scanCore.ScanType.ALL],
        enableMultiMode: false,
        enableAlbum: false
      });
      const elapsed = Date.now() - this.scanStartMs;
      if (elapsed > SCAN_TIMEOUT_MS) {
        this.lastResult = {
          status: 'Failure',
          rawValue: '',
          format: '',
          errorType: 'ScanTimeout'
        };
      } else if (result.originalValue.length === 0) {
        this.lastResult = {
          status: 'Failure',
          rawValue: '',
          format: '',
          errorType: 'Unknown'
        };
      } else {
        this.lastResult = {
          status: 'Success',
          rawValue: result.originalValue,
          format: String(result.scanType ?? ''),
          errorType: ''
        };
      }
    } catch (error) {
      const code = (error as BusinessError).code;
      if (code === 1000500002) {
        this.lastResult = { status: 'Exit', rawValue: '', format: '', errorType: 'Cancelled' };
      } else {
        this.lastResult = {
          status: 'Failure',
          rawValue: '',
          format: '',
          errorType: 'Unknown'
        };
      }
    }
    this.pageStatus = 'done';
  }
}
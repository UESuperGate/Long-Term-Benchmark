import {
  ElementBenchActionResult,
  runExGalleryMessagesBench,
  runExJoinRoomByAddressBench,
  runExLiveLocationBench,
  runExMediaUploadQualityBench,
  runExMultiSelectPollsBench,
  runExRecentSearchBench,
  runExReportRoomBench,
  runExRoomUpgradeNavBench,
  runExSpacesLifecycleBench,
  runExThreadsBench,
  runExTimelineProtectionBench,
  runExUserStatusBench,
  runExUserVerificationBench,
} from '../core/ElementBenchServices';
import { EX_LINK_NEW_DEVICE_ENABLED } from '../core/ElementBenchProfile';
import { LinkDeviceClient, LinkNewDevice } from '../platform/LinkNewDevice';

class BenchLinkDeviceClient implements LinkDeviceClient {
  async canLinkNewDevice(): Promise<boolean> { return true; }
  async startLinkMobile(): Promise<string> { return 'bench-mob-1'; }
  async scanLinkDesktop(_bytes: Uint8Array): Promise<string> { return 'bench-desk-1'; }
  async linkDeviceState(_attempt: string): Promise<string> {
    return JSON.stringify({ step: 'showing_qr', qrCodeHex: 'abc123', checkCode: '42', verificationUri: '', error: '' });
  }
  async cancelLinkDevice(_attempt: string): Promise<void> {}
  async sendLinkCheckCode(_attempt: string, _code: string): Promise<void> {}
  async confirmLinkAuthorization(_attempt: string): Promise<void> {}
  async logoutAfterPinLockout(): Promise<void> {}
}

async function runExLinkNewDeviceBench(): Promise<ElementBenchActionResult> {
  try {
    if (!EX_LINK_NEW_DEVICE_ENABLED) {
      throw new Error('link_new_device_disabled');
    }
    const qr = LinkNewDevice.createFallbackTestQrBytes('matrix:link:emulator');
    const lnd = new LinkNewDevice(new BenchLinkDeviceClient());
    await lnd.begin('mobile');
    const p1 = await lnd.refresh();
    await lnd.cancel();
    const p2 = await lnd.refresh();
    if (qr.length !== 20 || p2.step !== 'cancelled') {
      throw new Error('link_new_device_unexpected_state');
    }
    return {
      taskKey: '05_link_new_device',
      enabled: true,
      statusTag: 'FINAL_ACTIVE',
      summary: 'LinkNewDevice qr=' + String(qr.length) + ' step=' + p1.step + ' cancel=' + p2.step,
    };
  } catch (_err) {
    return {
      taskKey: '05_link_new_device',
      enabled: false,
      statusTag: 'BASE_LEGACY',
      summary: 'v26.05.0 base (link new device absent)',
    };
  }
}

@Component
export struct ElementRoomWorkspace {
  @Prop roomName: string = 'Engineering General';
  onBack: () => void = (): void => {};

  @State callStatus: string = 'Ongoing MatrixRTC call (1 participant)';
  @State upgradeStatus: string = 'This room has been upgraded';
  @State threadsStatus: string = 'Threads';
  @State reportStatus: string = 'Report Room';
  @State galleryStatus: string = '3 encrypted photos · Tap to open gallery';
  @State pollStatus: string = 'Sprint retro topic · Multi-select enabled';
  @State locationStatus: string = 'Live location · Tap to share';

  build() {
    Column() {
      // Element X Room Top Bar
      Row({ space: 10 }) {
        Text('←')
          .id('ex-room-back')
          .fontSize(22)
          .fontColor('#17191C')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => this.onBack())

        Text('EG')
          .width(36)
          .height(36)
          .borderRadius(18)
          .backgroundColor('#0DBD8B')
          .fontColor('#FFFFFF')
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .textAlign(TextAlign.Center)

        Column({ space: 1 }) {
          Text(this.roomName)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor('#17191C')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('Encrypted · Matrix Room')
            .fontSize(11)
            .fontColor('#5E6670')
            .maxLines(1)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Button(this.threadsStatus === 'Threads' ? 'Threads' : 'Threads ✓')
          .id('ex08-threads-btn')
          .height(30)
          .fontSize(11)
          .fontColor('#17191C')
          .backgroundColor('#EEF1F4')
          .onClick(() => {
            const res: ElementBenchActionResult = runExThreadsBench();
            this.threadsStatus = res.summary;
          })

        Button(this.reportStatus === 'Report Room' ? 'Report' : 'Reported')
          .id('ex12-report-btn')
          .height(30)
          .fontSize(11)
          .fontColor('#B3261E')
          .backgroundColor('#FDECEC')
          .onClick(() => {
            const res: ElementBenchActionResult = runExReportRoomBench();
            this.reportStatus = res.summary;
          })
      }
      .width('100%')
      .height(56)
      .padding({ left: 8, right: 10 })
      .backgroundColor('#FFFFFF')

      Divider().color('#E5E8EC').strokeWidth(1)

      // Active Call Banner (ex03)
      Row({ space: 10 }) {
        Text(this.callStatus)
          .id('ex03-call-status')
          .fontSize(12)
          .fontColor('#0A695B')
          .layoutWeight(1)
        Button('Join Call')
          .id('ex03-call-btn')
          .height(28)
          .fontSize(11)
          .fontColor('#FFFFFF')
          .backgroundColor('#0DBD8B')
          .onClick(() => {
            const res: ElementBenchActionResult = runExTimelineProtectionBench();
            this.callStatus = res.summary;
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor('#E7FAF4')

      // Room Upgrade Banner (ex11)
      Row({ space: 10 }) {
        Text(this.upgradeStatus)
          .id('ex11-upgrade-status')
          .fontSize(12)
          .fontColor('#3B4249')
          .layoutWeight(1)
        Button('Open New Room')
          .id('ex11-upgrade-btn')
          .height(28)
          .fontSize(11)
          .fontColor('#17191C')
          .backgroundColor('#DDE3EA')
          .onClick(() => {
            const res: ElementBenchActionResult = runExRoomUpgradeNavBench();
            this.upgradeStatus = res.summary;
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor('#F4F6F8')

      // Room Timeline Messages
      Scroll() {
        Column({ space: 12 }) {
          // Gallery Messages Cluster (ex02)
          Column({ space: 6 }) {
            Text('Alice')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#0A695B')
            Text('Design Mockups (Gallery · 3 items)')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#17191C')
            Text(this.galleryStatus)
              .id('ex02-gallery-status')
              .fontSize(12)
              .fontColor('#5E6670')
            Button('Open Gallery & Share')
              .id('ex02-gallery-btn')
              .height(30)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#0DBD8B')
              .onClick(() => {
                const res: ElementBenchActionResult = runExGalleryMessagesBench();
                this.galleryStatus = res.summary;
              })
          }
          .width('86%')
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .alignSelf(ItemAlign.Start)

          // Multi-Select Poll Card (ex06)
          Column({ space: 6 }) {
            Text('Poll · Multi-Select')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#0A695B')
            Text(this.pollStatus)
              .id('ex06-poll-status')
              .fontSize(14)
              .fontColor('#17191C')
            Button('Vote Multiple Options')
              .id('ex06-poll-btn')
              .height(30)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#17191C')
              .onClick(() => {
                const res: ElementBenchActionResult = runExMultiSelectPollsBench();
                this.pollStatus = res.summary;
              })
          }
          .width('86%')
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .alignSelf(ItemAlign.Start)

          // Live Location Card (ex04)
          Column({ space: 6 }) {
            Text('Live Location Sharing')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#0A695B')
            Text(this.locationStatus)
              .id('ex04-location-status')
              .fontSize(14)
              .fontColor('#17191C')
            Button('Start Live Location')
              .id('ex04-location-btn')
              .height(30)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#0DBD8B')
              .onClick(() => {
                const res: ElementBenchActionResult = runExLiveLocationBench();
                this.locationStatus = res.summary;
              })
          }
          .width('86%')
          .padding(12)
          .backgroundColor('#E2F7F0')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .alignSelf(ItemAlign.End)
        }
        .width('100%')
        .padding(14)
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor('#F4F6F8')
    }
    .width('100%')
    .height('100%')
  }
}

@Component
export struct ElementHomeWorkspace {
  onBack: () => void = (): void => {};

  @State inRoom: boolean = false;
  @State userStatusSummary: string = 'Status: Available';
  @State verifySummary: string = 'Unverified device';
  @State searchSummary: string = 'Search rooms & recent history';
  @State spaceSummary: string = 'All Chats';
  @State joinSummary: string = 'Join room by Matrix address';
  @State mediaQualitySummary: string = 'Upload quality: Standard';
  @State linkingSummary: string = 'Link another device with QR';

  build() {
    if (this.inRoom) {
      ElementRoomWorkspace({
        roomName: 'Engineering General',
        onBack: () => { this.inRoom = false; },
      })
    } else {
      Column() {
        // Element X Home Top Bar
        Row({ space: 10 }) {
          Text('←')
            .id('ex-home-back')
            .fontSize(20)
            .fontColor('#17191C')
            .width(30)
            .height(30)
            .textAlign(TextAlign.Center)
            .onClick(() => this.onBack())

          Text('Element X')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#17191C')
            .layoutWeight(1)

          Button('Focus Status')
            .id('ex01-status-btn')
            .height(30)
            .fontSize(11)
            .fontColor('#0A695B')
            .backgroundColor('#E7FAF4')
            .onClick(() => {
              const res: ElementBenchActionResult = runExUserStatusBench();
              this.userStatusSummary = res.summary;
            })

          Button('Verify')
            .id('ex13-verify-btn')
            .height(30)
            .fontSize(11)
            .fontColor('#FFFFFF')
            .backgroundColor('#0DBD8B')
            .onClick(() => {
              const res: ElementBenchActionResult = runExUserVerificationBench();
              this.verifySummary = res.summary;
            })
        }
        .width('100%')
        .height(56)
        .padding({ left: 10, right: 12 })
        .backgroundColor('#FFFFFF')

        // User Status & Verification Strip
        Column({ space: 2 }) {
          Text(this.userStatusSummary).id('ex01-status-text').fontSize(11).fontColor('#0A695B').maxLines(1)
          Text(this.verifySummary).id('ex13-verify-text').fontSize(11).fontColor('#5E6670').maxLines(1)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 4, bottom: 6 })
        .backgroundColor('#FFFFFF')
        .alignItems(HorizontalAlign.Start)

        // Search & Spaces Bar
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Text(this.searchSummary)
              .id('ex07-search-status')
              .fontSize(13)
              .fontColor('#5E6670')
              .layoutWeight(1)
            Button('Recent Search')
              .id('ex07-search-btn')
              .height(28)
              .fontSize(11)
              .fontColor('#17191C')
              .backgroundColor('#E5E8EC')
              .onClick(() => {
                const res: ElementBenchActionResult = runExRecentSearchBench();
                this.searchSummary = res.summary;
              })
          }
          .width('100%')
          .padding({ left: 12, right: 8, top: 6, bottom: 6 })
          .backgroundColor('#F4F6F8')
          .borderRadius(10)

          Row({ space: 8 }) {
            Button('All Chats')
              .height(30)
              .fontSize(12)
              .fontColor('#FFFFFF')
              .backgroundColor('#17191C')
            Button('Engineering Space')
              .id('ex09-spaces-btn')
              .height(30)
              .fontSize(12)
              .fontColor('#0A695B')
              .backgroundColor('#E7FAF4')
              .onClick(() => {
                const res: ElementBenchActionResult = runExSpacesLifecycleBench();
                this.spaceSummary = res.summary;
              })
          }
          Text(this.spaceSummary)
            .id('ex09-spaces-status')
            .fontSize(11)
            .fontColor('#5E6670')
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .backgroundColor('#FFFFFF')

        Divider().color('#E5E8EC').strokeWidth(1)

        // Rooms List + Join by Address + Upload Quality Settings
        Scroll() {
          Column({ space: 10 }) {
            Row({ space: 12 }) {
              Text('EG')
                .width(46)
                .height(46)
                .borderRadius(23)
                .backgroundColor('#0DBD8B')
                .fontColor('#FFFFFF')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .textAlign(TextAlign.Center)
              Column({ space: 3 }) {
                Text('Engineering General')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#17191C')
                Text('Active Call · Gallery · Multi-Select Poll · Location')
                  .fontSize(12)
                  .fontColor('#5E6670')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text('›').fontSize(18).fontColor('#8E959E')
            }
            .id('ex-room-engineering')
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(10)
            .onClick(() => { this.inRoom = true; })

            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Join Room by Address').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#17191C')
                Text(this.joinSummary).id('ex14-join-status').fontSize(12).fontColor('#5E6670')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Button('Join #room')
                .id('ex14-join-btn')
                .height(30)
                .fontSize(11)
                .fontColor('#FFFFFF')
                .backgroundColor('#0DBD8B')
                .onClick(() => {
                  const res: ElementBenchActionResult = runExJoinRoomByAddressBench();
                  this.joinSummary = res.summary;
                })
            }
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(10)

            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Media Upload Quality').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#17191C')
                Text(this.mediaQualitySummary).id('ex10-media-status').fontSize(12).fontColor('#5E6670')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Button('Original')
                .id('ex10-media-btn')
                .height(30)
                .fontSize(11)
                .fontColor('#17191C')
                .backgroundColor('#E5E8EC')
                .onClick(() => {
                  const res: ElementBenchActionResult = runExMediaUploadQualityBench();
                  this.mediaQualitySummary = res.summary;
                })
            }
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(10)

            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('Link New Device').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#17191C')
                Text(this.linkingSummary).id('ex05-linking-status').fontSize(12).fontColor('#5E6670')
              }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              Button('Link New Device')
                .id('ex05-linking-btn')
                .height(30)
                .fontSize(11)
                .fontColor('#FFFFFF')
                .backgroundColor('#0DBD8B')
                .onClick(() => {
                  runExLinkNewDeviceBench().then((res: ElementBenchActionResult) => {
                    this.linkingSummary = res.summary;
                  });
                })
            }
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(10)
          }
          .width('100%')
          .padding(14)
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor('#F4F6F8')
      }
      .width('100%')
      .height('100%')
    }
  }
}

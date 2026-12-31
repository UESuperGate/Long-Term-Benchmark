import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { TelegramClientFacade } from '../core/TelegramClientFacade';
import { TelegramPreferencesStore } from '../platform/TelegramPreferencesStore';

@Entry
@Component
struct ChatTimelinePage {
  private facade: TelegramClientFacade = new TelegramClientFacade();
  @State topicsCount: number = 0;
  @State translatedText: string = '';
  @State isTranslated: boolean = false;
  @State savedWorkCount: number = 0;
  @State selectedQuality: string = 'auto';
  @State playbackSpeed: number = 1.0;
  @State stealthOn: boolean = false;
  @State storyReactionCount: number = 0;
  @State audioDecoded: boolean = false;
  @State reportsCount: number = 0;
  @State wpId: string = 'default';
  @State composerText: string = '';
  @State sentNotes: string[] = [];

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    this.facade = new TelegramClientFacade(new TelegramPreferencesStore(ctx.filesDir));
    this.syncState();
  }

  private syncState(): void {
    this.topicsCount = this.facade.topics.topics.length;
    this.savedWorkCount = this.facade.savedMessages.filterByTag('work').length;
    this.selectedQuality = this.facade.giftsAndVideo.preferredQuality;
    this.playbackSpeed = this.facade.giftsAndVideo.playbackSpeed;
    this.stealthOn = this.facade.storyWidgets.stealthActiveUntilMs > 0;
    this.storyReactionCount = this.facade.storyWidgets.storyReactionCount;
    this.reportsCount = this.facade.publicStoriesReport.hiddenStoryIds.size;
    const wp = this.facade.foldersAndArchive.chatWallpapers.get('c1');
    this.wpId = wp !== undefined ? wp : 'default';
  }

  build() {
    Column() {
      // ChatActivity ActionBar
      Row({ space: 10 }) {
        Text('←')
          .id('tg-chat-back')
          .fontSize(22)
          .fontColor('#FFFFFF')
          .width(34)
          .height(34)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.facade.messages.popRoute();
            router.back();
          })

        Text('TD')
          .width(38)
          .height(38)
          .borderRadius(19)
          .backgroundColor('#4D96FF')
          .fontColor('#FFFFFF')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .textAlign(TextAlign.Center)

        Column({ space: 2 }) {
          Text('Telegram Dev Forum')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
          Text(this.topicsCount > 0 ? `${this.topicsCount} topic(s) · Release Notes` : 'General · 42 members')
            .fontSize(12)
            .fontColor('#D4E7F7')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Text('+ Topic')
          .id('tg-create-topic-btn')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor('#3F6789')
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(14)
          .onClick(() => {
            this.facade.topics.createTopic('Release Notes', true);
            this.syncState();
          })
      }
      .width('100%')
      .height(56)
      .padding({ left: 8, right: 12 })
      .backgroundColor('#517DA2')

      // Forum Topic Chip Strip
      Row({ space: 8 }) {
        Text('# General')
          .fontSize(12)
          .fontColor('#FFFFFF')
          .backgroundColor('#517DA2')
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .borderRadius(12)

        if (this.topicsCount > 0) {
          Text('# Release Notes')
            .id('tg-topic-release-notes')
            .fontSize(12)
            .fontColor('#1C3D5A')
            .backgroundColor('#DDF0FF')
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(12)
        }
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 6, bottom: 6 })
      .backgroundColor('#FFFFFF')

      // Real-Time Translate Bar
      Row({ space: 8 }) {
        Text(this.isTranslated ? 'Translated to English' : 'Spanish detected in chat')
          .fontSize(12)
          .fontColor('#3B6D96')
          .layoutWeight(1)

        Text(this.isTranslated ? 'Translated ✓' : 'Translate to English')
          .id('tg-translate-btn')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#3390EC')
          .onClick(() => {
            const out = this.facade.translate.translateMessages('chat_1', ['Hola equipo']);
            if (out.length > 0) {
              this.translatedText = out[0];
              this.isTranslated = true;
            }
          })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .backgroundColor('#F7FAFC')

      // Chat Wallpaper & Message Bubbles
      Scroll() {
        Column({ space: 10 }) {
          // Story & Moderation Strip inside Chat Header Area
          Row({ space: 8 }) {
            Text(this.stealthOn ? 'Stealth Active' : 'Stealth 15m')
              .id('tg-stealth-btn')
              .fontSize(11)
              .fontColor(this.stealthOn ? '#FFFFFF' : '#3B6D96')
              .backgroundColor(this.stealthOn ? '#2E8540' : '#FFFFFF')
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(12)
              .onClick(() => {
                this.facade.storyWidgets.activateStealthMode(999999, true);
                this.syncState();
              })

            Text(this.storyReactionCount > 0 ? `♥ ${this.storyReactionCount}` : '♥ Story')
              .id('tg-story-react-btn')
              .fontSize(11)
              .fontColor(this.storyReactionCount > 0 ? '#FFFFFF' : '#3B6D96')
              .backgroundColor(this.storyReactionCount > 0 ? '#E53935' : '#FFFFFF')
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(12)
              .onClick(() => {
                this.facade.storyWidgets.tapReactionWidget();
                this.syncState();
              })

            Text(this.reportsCount > 0 ? `Reported (${this.reportsCount})` : 'Report Spam')
              .id('tg-report-btn')
              .fontSize(11)
              .fontColor(this.reportsCount > 0 ? '#FFFFFF' : '#B83B2B')
              .backgroundColor(this.reportsCount > 0 ? '#C0392B' : '#FFFFFF')
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
              .borderRadius(12)
              .onClick(() => {
                this.facade.publicStoriesReport.submitReport('story_9', 'spam', true);
                this.syncState();
              })
          }
          .width('100%')

          // Incoming Bubble (Elena) with Translate + Save #work
          Column({ space: 6 }) {
            Text('Elena')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#3390EC')
            Text(this.isTranslated ? `${this.translatedText} (Hola equipo)` : 'Hola equipo')
              .fontSize(15)
              .fontColor('#1A1A1A')
            Row({ space: 10 }) {
              Text('10:02')
                .fontSize(11)
                .fontColor('#8E959E')
              Text(this.savedWorkCount > 0 ? `Saved #work (${this.savedWorkCount})` : 'Save #work')
                .id('tg-save-work-btn')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3390EC')
                .onClick(() => {
                  this.facade.savedMessages.addSavedMessage({ id: 1, originPeer: 'p1', tag: 'work', text: 'spec' });
                  this.syncState();
                })
            }
          }
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .constraintSize({ maxWidth: '84%' })
          .alignSelf(ItemAlign.Start)

          // Outgoing Code Highlight Bubble
          Column({ space: 4 }) {
            Text(this.facade.codeHighlighter.highlight('ts', 'const ok = true;'))
              .id('tg-code-bubble')
              .fontSize(13)
              .fontColor('#1C3D5A')
              .padding(8)
              .backgroundColor('#DCEFD0')
              .borderRadius(8)
            Text('10:03 ✓✓')
              .fontSize(11)
              .fontColor('#5B8A55')
              .alignSelf(ItemAlign.End)
          }
          .padding(10)
          .backgroundColor('#EFFDDE')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .constraintSize({ maxWidth: '84%' })
          .alignSelf(ItemAlign.End)

          // Incoming Video Message Bubble with Quality Picker
          Column({ space: 6 }) {
            Text('Release Demo.mp4')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A1A1A')
            Row({ space: 8 }) {
              Text(this.audioDecoded ? '▶ 1.5x PCM' : '▶ 0:24')
                .id('tg-audio-play-btn')
                .fontSize(12)
                .fontColor('#FFFFFF')
                .backgroundColor('#3390EC')
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .borderRadius(10)
                .onClick(() => {
                  if (this.facade.files.decodeAudioFrames(48000, 1.5, false)) {
                    this.audioDecoded = true;
                  }
                })

              Text(this.selectedQuality === '720p' ? `720p · ${this.playbackSpeed}x` : 'Quality: Auto')
                .id('tg-video-quality-btn')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor('#3B6D96')
                .backgroundColor('#E7F2FA')
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .borderRadius(10)
                .onClick(() => {
                  this.facade.giftsAndVideo.selectVideoQuality('720p', 1.5);
                  this.syncState();
                })
            }
          }
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(12)
          .alignItems(HorizontalAlign.Start)
          .constraintSize({ maxWidth: '84%' })
          .alignSelf(ItemAlign.Start)

          ForEach(this.sentNotes, (note: string, idx: number) => {
            Column({ space: 2 }) {
              Text(note)
                .fontSize(14)
                .fontColor('#1A1A1A')
              Text('Just now ✓')
                .fontSize(10)
                .fontColor('#5B8A55')
            }
            .padding(10)
            .backgroundColor('#EFFDDE')
            .borderRadius(12)
            .alignSelf(ItemAlign.End)
          }, (note: string, idx: number) => `${idx}_${note}`)
        }
        .width('100%')
        .padding(12)
      }
      .width('100%')
      .layoutWeight(1)
      .backgroundColor(this.wpId === 'wp_sunset' ? '#F3D5C0' : '#D8E4EC')

      // Bottom Message Composer
      Row({ space: 8 }) {
        TextInput({ placeholder: 'Message', text: this.composerText })
          .layoutWeight(1)
          .height(40)
          .backgroundColor('#F4F6F8')
          .borderRadius(20)
          .padding({ left: 14, right: 14 })
          .onChange((val: string) => {
            this.composerText = val;
          })

        Button('Send')
          .height(36)
          .fontSize(13)
          .fontColor('#FFFFFF')
          .backgroundColor('#3390EC')
          .onClick(() => {
            const trimmed = this.composerText.trim();
            if (trimmed.length > 0) {
              this.sentNotes = [...this.sentNotes, trimmed];
              this.composerText = '';
            }
          })
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 8, bottom: 8 })
      .backgroundColor('#FFFFFF')
    }
    .width('100%')
    .height('100%')
  }
}

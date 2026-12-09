import {
  CallbackReadingPageOwner,
  ReadingIntegrationState,
  ReadingPageOwner
} from '../integration/ReadingPageIntegration';

@Entry
@Component
struct Index {
  @State articleTitle: string = 'Ada Lovelace';
  @State articleOpen: boolean = false;
  @State lastAction: string = 'Ready';
  private runtimeOwnerId: string = 'Index:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private joinChallenge(): void {
    this.lastAction = 'join_ignored';
  }

  private openArticle(): void {
    this.articleOpen = true;
    this.lastAction = 'article_opened';
  }

  private refreshChallengeSurface(): void {
    this.lastAction = 'refreshed';
  }

  createRuntimeOwner(): ReadingPageOwner {
    return new CallbackReadingPageOwner(
      async (): Promise<void> => {},
      async (): Promise<void> => { this.refreshChallengeSurface(); },
      async (): Promise<void> => { this.joinChallenge(); },
      async (): Promise<void> => { this.openArticle(); },
      (): ReadingIntegrationState => ({
        name: this.articleOpen ? 'article_open' : 'standard', streak: 0
      }),
      (): boolean => this.articleOpen,
      (): boolean => false,
      (): string => this.runtimeOwnerId
    );
  }

  build() {
    Column({ space: 12 }) {
      Text('Wikipedia')
        .fontSize(26)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text(this.articleTitle)
        .fontSize(18)
        .width('100%')
      Text('Step: ' + this.lastAction)
        .fontSize(12)
        .fontColor('#54595D')
        .width('100%')

      Scroll() {
        Column({ space: 12 }) {
          Button('Join challenge')
            .id('join_challenge_btn')
            .width('100%')
            .onClick(() => {
              this.joinChallenge();
            })
          Button(this.articleOpen ? 'Article open' : 'Open article')
            .id('open_article_btn')
            .width('100%')
            .onClick(() => {
              this.openArticle();
            })
          Button('Refresh')
            .id('refresh_challenge_btn')
            .width('100%')
            .onClick(() => {
              this.refreshChallengeSurface();
            })
          Text('State: ' + (this.articleOpen ? 'article_open' : 'standard'))
            .fontSize(13)
            .width('100%')
          Text('Streak: 0')
            .fontSize(13)
            .width('100%')
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(20)
  }
}

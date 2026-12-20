@Entry
@Component
struct ChallengeCard {
  @LocalStorageProp('title') title: string = 'Reading Challenge';
  @LocalStorageProp('subtitle') subtitle: string = '';
  @LocalStorageProp('streakLabel') streakLabel: string = '';
  @LocalStorageProp('stateName') stateName: string = 'loading';
  @LocalStorageProp('combination') combination: string = 'loading';
  @LocalStorageProp('cta') cta: string = 'Open';
  @LocalStorageProp('layout') layout: string = 'small';
  @LocalStorageProp('sizeName') sizeName: string = 'full';
  build() {
    Column({ space: 4 }) {
      Text('Wikipedia · Reading Challenge').fontSize(11).maxLines(1)
        .fontColor($r('sys.color.ohos_id_color_text_secondary'))
      Text(this.title).id('challenge-widget-title').fontSize(16).maxLines(1)
        .fontWeight(FontWeight.Bold).fontColor($r('sys.color.ohos_id_color_text_primary'))
      Text(this.subtitle).id('challenge-widget-subtitle').fontSize(12).maxLines(2)
        .fontColor($r('sys.color.ohos_id_color_text_secondary'))
      if (this.streakLabel) {
        Text('Streak ' + this.streakLabel).id('challenge-widget-streak').fontSize(18)
          .fontWeight(FontWeight.Medium)
      }
      Text(this.combination + ' · ' + this.layout + '/' + this.sizeName)
        .id('challenge-widget-meta').fontSize(10)
        .fontColor($r('sys.color.ohos_id_color_text_secondary'))
      Button(this.cta).id('challenge-widget-cta').fontSize(12).height(28)
        .onClick(() => postCardAction(this, {
          action: 'router',
          abilityName: 'EntryAbility',
          params: { wikiShortcut: 'reading_challenge', challengeState: this.stateName }
        }))
    }
    .id('wikipedia-reading-challenge-widget')
    .alignItems(HorizontalAlign.Start)
    .width('100%').height('100%').padding(10)
    .backgroundColor($r('sys.color.ohos_id_color_background'))
    .borderRadius(16)
  }
}

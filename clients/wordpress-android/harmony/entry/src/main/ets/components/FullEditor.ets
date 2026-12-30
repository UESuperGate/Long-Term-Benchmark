@Component
export struct FullImageTransformPreview {
  @Prop source: string = '';
  @Prop rotation: number = 0;
  @Prop crop: string = '';
  build() {
    Column({ space: 6 }) {
      if (this.source.startsWith('https://') || this.source.startsWith('data:') || this.source.startsWith('file://')) {
        Image(this.source)
          .width('100%')
          .height(this.crop === 'square' ? 280 : this.crop === 'wide' ? 160 : 240)
          .objectFit(this.crop ? ImageFit.Cover : ImageFit.Contain)
          .rotate({ angle: this.rotation })
          .borderRadius(8)
        Text('Preview · ' + (this.crop || 'original') + ' · ' + this.rotation + '°').fontSize(11).fontColor('#687781')
      } else {
        Text('Preview unavailable for metadata-only local selection').fontSize(12).fontColor('#687781')
      }
    }.width('100%')
  }
}

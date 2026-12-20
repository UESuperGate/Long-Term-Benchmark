@Entry
@Component
struct FeaturedCard {
  @LocalStorageProp('title') title:string='Featured article';
  @LocalStorageProp('description') description:string='';
  @LocalStorageProp('url') url:string='';
  @LocalStorageProp('image') image:string='';
  @LocalStorageProp('warning') warning:string='';
  build(){
    Column({space:4}){
      Text('Wikipedia · Featured article').fontSize(11).maxLines(1).fontColor($r('sys.color.ohos_id_color_text_secondary'))
      Row({space:8}){
        if(this.image){Image(this.image).width(48).height(48).objectFit(ImageFit.Cover).borderRadius(4)}
        Text(this.title).id('featured-widget-title').fontSize(16).maxLines(2).layoutWeight(1).fontWeight(FontWeight.Bold).fontColor($r('sys.color.ohos_id_color_text_primary'))
      }.width('100%')
      Text(this.description).id('featured-widget-description').fontSize(12).maxLines(1).fontColor($r('sys.color.ohos_id_color_text_secondary'))
      Row({space:4}){
        if(this.warning){Text(this.warning).id('featured-widget-warning').fontSize(9).maxLines(2).layoutWeight(1)}
        Button('Refresh').id('featured-widget-refresh').fontSize(10).height(22).onClick(()=>postCardAction(this,{action:'message',params:{refresh:true}}))
      }.width('100%')
    }.id('wikipedia-featured-widget').alignItems(HorizontalAlign.Start).width('100%').height('100%').padding(10)
      .backgroundColor($r('sys.color.ohos_id_color_background')).borderRadius(16)
      .onClick(()=>{if(this.url)postCardAction(this,{action:'router',abilityName:'EntryAbility',params:{wikiArticle:this.url}});})
  }
}

@Entry
@Component
struct SearchCard {
  @LocalStorageProp('label') label:string='Search Wikipedia';
  build(){
    Row({space:8}){
      Image($r('app.media.shortcut_search')).width(24).height(24).objectFit(ImageFit.Contain)
      Text(this.label).fontSize(14).minFontSize(10).maxFontSize(14).fontColor($r('sys.color.ohos_id_color_text_primary')).layoutWeight(1).maxLines(1)
    }.id('wikipedia-search-widget').width('100%').height('100%').padding(12)
      .backgroundColor($r('sys.color.ohos_id_color_background')).borderRadius(16)
      .onClick(()=>postCardAction(this,{action:'router',abilityName:'EntryAbility',params:{wikiShortcut:'search'}}))
  }
}

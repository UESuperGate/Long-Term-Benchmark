// Implementation: HomePage
// features/viewfolder/api/src/main/kotlin/io/element/android/features/viewfolder/api/TextFileViewer.kt
@ComponentV2
export struct ElementTextFileViewer {
  @Param lines?: string[] = undefined

  build() {
    List() {
      ForEach(this.lines ?? [], (line: string) => {
        ListItem() { Text(line).fontFamily('monospace').fontColor($r('app.color.compound_text_primary')).copyOption(CopyOptions.LocalDevice) }
      }, (line: string, index: number) => index + ':' + line)
    }.width('100%').height('100%')
  }
}

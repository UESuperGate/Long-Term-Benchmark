import { EditPostBloggingPromptRouteParams } from '../navigation/CommonRouteParams';
import { BloggingPromptRow, BloggingPromptsListPageViewModel } from './viewmodel/BloggingPromptsListPageViewModel'

interface BloggingPromptsRouteParams {
  state?: string
  prompts?: BloggingPromptRow[]
}

@Builder
export function BloggingPromptsListPageBuilder() { BloggingPromptsListPage() }

@ComponentV2
export struct BloggingPromptsListPage {
  private pathStack: NavPathStack = new NavPathStack()
  @Local private vm: BloggingPromptsListPageViewModel = new BloggingPromptsListPageViewModel()

  @Builder
  private promptRow(item: BloggingPromptRow) {
    Column({ space: 4 }) {
      Text(item.text).fontSize(16).fontWeight(FontWeight.Bold).fontFamily('serif')
      Row() {
        Text(item.formattedDate).fontSize(12).fontColor($r('sys.color.font_secondary'))
        Text($r('app.string.blogging_prompts_list_subtitle_divider')).padding({ left: 8, right: 8 }).fontSize(12)
        if (item.answersCount === 0) {
          Text($r('app.string.blogging_prompts_list_number_of_answers_zero')).fontSize(12)
        } else if (item.answersCount === 1) {
          Text($r('app.string.blogging_prompts_list_number_of_answers_one')).fontSize(12)
        } else {
          Text($r('app.string.blogging_prompts_list_number_of_answers_other', item.answersCount)).fontSize(12)
        }
        if (item.isAnswered) {
          Text($r('app.string.blogging_prompts_list_subtitle_divider')).padding({ left: 8, right: 8 }).fontSize(12)
          Text($r('app.string.blogging_prompts_list_answered_prompt')).fontColor($r('app.color.green_50')).fontSize(12)
        }
      }.width('100%')
    }.width('100%').padding(16).alignItems(HorizontalAlign.Start)
      .onClick(() => {
        const nav: EditPostBloggingPromptRouteParams = {
          bloggingPromptId: item.id,
          entryPoint: 'BLOGGING_PROMPTS_LIST'
        };
        this.pathStack.pushPathByName('EditPostPage', nav);
      })
  }

  @Builder
  private emptyState(title: Resource, subtitle: Resource | undefined) {
    Column({ space: 8 }) {
      Text(title).fontSize(20).fontWeight(FontWeight.Medium).textAlign(TextAlign.Center)
      if (subtitle !== undefined) { Text(subtitle).fontSize(14).textAlign(TextAlign.Center) }
    }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).padding(16)
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('‹').onClick(() => this.pathStack.pop())
          Text($r('app.string.blogging_prompts_list_title')).fontSize(20).layoutWeight(1)
        }.width('100%').height(56)
        if (this.vm.state === 'loading') {
          Column() { LoadingProgress().width(48).height(48) }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
        } else if (this.vm.state === 'fetchError') {
          this.emptyState($r('app.string.blogging_prompts_list_error_fetch_title'), $r('app.string.blogging_prompts_list_error_fetch_subtitle'))
        } else if (this.vm.state === 'networkError') {
          this.emptyState($r('app.string.no_connection_error_title'), $r('app.string.no_connection_error_description'))
        } else if (this.vm.state === 'content') {
          if (this.vm.prompts.length === 0) {
            this.emptyState($r('app.string.blogging_prompts_list_no_prompts'), undefined)
          } else {
            List() {
              ForEach(this.vm.prompts, (item: BloggingPromptRow, index: number) => {
                ListItem() {
                  Column() {
                    if (index > 0) { Divider() }
                    this.promptRow(item)
                  }.width('100%')
                }
              }, (item: BloggingPromptRow) => `${item.id}-${item.text}-${item.formattedDate}-${item.answersCount}-${item.isAnswered}`)
            }.width('100%').layoutWeight(1)
          }
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Start)
    }.hideTitleBar(true).backgroundColor($r('sys.color.background_primary'))
      .onReady((ctx: NavDestinationContext) => {
        this.pathStack = ctx.pathStack
        // TODO(data-layer): replace the optional mock snapshot with the prompts repository.
        const params = ctx.pathInfo.param as BloggingPromptsRouteParams | undefined
        if (params?.state) this.vm.state = params.state
        if (params?.prompts) this.vm.prompts = params.prompts
      })
  }
}

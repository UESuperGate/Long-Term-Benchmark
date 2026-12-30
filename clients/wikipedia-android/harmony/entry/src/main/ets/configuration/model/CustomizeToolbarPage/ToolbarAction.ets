export class ToolbarAction {
  id: number
  title: ResourceStr
  icon: Resource

  constructor(id: number, title: ResourceStr, icon: Resource) {
    this.id = id
    this.title = title
    this.icon = icon
  }
}

export function allToolbarActions(): ToolbarAction[] {
  return [
    new ToolbarAction(0, $r('app.string.article_menu_bar_save_button'), $r('app.media.ic_bookmark_border_white_24dp')),
    new ToolbarAction(1, $r('app.string.article_menu_bar_language_button'), $r('app.media.ic_translate_white_24dp')),
    new ToolbarAction(2, $r('app.string.menu_page_find_in_page'), $r('app.media.ic_find_in_page_24px')),
    new ToolbarAction(3, $r('app.string.article_menu_bar_theme_button'), $r('app.media.ic_icon_format_size')),
    new ToolbarAction(4, $r('app.string.article_menu_bar_contents_button'), $r('app.media.ic_icon_list')),
    new ToolbarAction(5, $r('app.string.menu_page_article_share'), $r('app.media.ic_share')),
    new ToolbarAction(6, $r('app.string.menu_page_watch'), $r('app.media.ic_baseline_star_outline_24')),
    new ToolbarAction(7, $r('app.string.menu_page_talk_page'), $r('app.media.ic_icon_speech_bubbles_ooui_ltr')),
    new ToolbarAction(8, $r('app.string.menu_page_edit_history'), $r('app.media.ic_icon_revision_history_apps')),
    new ToolbarAction(13, $r('app.string.action_item_view_on_map'), $r('app.media.baseline_location_on_24')),
    new ToolbarAction(9, $r('app.string.menu_new_tab'), $r('app.media.ic_add_gray_white_24dp')),
    new ToolbarAction(10, $r('app.string.home'), $r('app.media.ic_home_filled_24dp')),
    new ToolbarAction(11, $r('app.string.action_item_categories'), $r('app.media.ic_category_black_24dp')),
    new ToolbarAction(12, $r('app.string.menu_edit_article'), $r('app.media.ic_mode_edit_white_24dp'))
  ]
}

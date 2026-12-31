@ComponentV2
export struct ConversationStatusBadge {
  @Param status: string = ''
  @Param isBot: boolean = false

  private label(): Resource {
    if (this.isBot) { return $r('app.string.unified_support_status_ai_assistant') }
    switch (this.status.toLowerCase()) {
      case 'open':
      case 'new':
      case 'hold':
      case 'pending': return $r('app.string.he_support_status_ongoing')
      case 'solved': return $r('app.string.he_support_status_solved')
      case 'closed': return $r('app.string.he_support_status_closed')
      default: return $r('app.string.he_support_status_unknown')
    }
  }

  build() {
    Text(this.label()).fontSize(11).padding({ left: 6, right: 6, top: 2, bottom: 2 })
      .borderRadius(4).backgroundColor($r('app.color.design_default_color_primary')).opacity(0.8)
  }
}

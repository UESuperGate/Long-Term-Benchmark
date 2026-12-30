import { TalkReplyItem } from '../model/TalkTopicPage/TalkReplyItem'
import { TalkApi, TalkThread } from '../model/TalkApi'
import { SettingsStore } from '../../configuration/model/SettingsStore'
import { common } from '@kit.AbilityKit'

@ObservedV2
export class TalkTopicPageViewModel {
  @Trace pageTitle: string = ''
  @Trace pageUri: string = ''
  @Trace topicName: string = ''
  @Trace topicId: string = ''
  @Trace topicHtml: string = ''
  @Trace otherContent: string = ''
  @Trace topicLevel: number = 1
  @Trace topicAuthor: string = ''
  @Trace query: string = ''
  @Trace searching: boolean = false
  @Trace loading: boolean = true
  @Trace error: string = ''
  @Trace subscribed: boolean = false
  @Trace loggedIn: boolean = false
  @Trace expandDefault: boolean = true
  @Trace replies: TalkReplyItem[] = []
  @Trace visibleReplies: TalkReplyItem[] = []
  @Trace scrollTargetId: string = ''
  @Trace sectionId: number = -1
  @Trace undoRevisionId: number = -1
  @Trace undoSubject: string = ''
  @Trace undoBody: string = ''
  @Trace undoTopicId: string = ''
  private source: TalkReplyItem[] = []
  private api: TalkApi = new TalkApi()
  private context?: common.UIAbilityContext

  loadPreferences(context: common.UIAbilityContext): void {
    this.context = context
    this.expandDefault = SettingsStore.readBoolean(context, 'talkTopicExpandAll', true)
  }

  configure(title: string, uri: string, topicName: string, topicId: string, query: string,
    replyId: string, sectionId: number, loggedIn: boolean): void {
    this.pageTitle = title
    this.pageUri = uri
    this.topicName = topicName
    this.topicId = topicId
    this.query = query
    this.searching = query.length > 0
    this.scrollTargetId = replyId
    this.sectionId = sectionId
    this.loggedIn = loggedIn
    this.api = new TalkApi(uri.match(/^https?:\/\/([^.]+)/)?.[1] || 'en')
    this.reload()
  }

  async reload(): Promise<void> {
    this.loading = true
    this.error = ''
    try {
      const threads = await this.api.pageThreads(this.pageTitle)
      const selected = threads.find((item: TalkThread) => item.id === this.topicId || item.name === this.topicName)
      const topic = selected || threads[0]
      if (!topic) { this.setTopic('', '', []); return }
      this.topicHtml = topic.html || ''
      this.topicName = topic.name || this.topicName
      this.topicId = topic.id || this.topicId
      this.topicAuthor = topic.author || ''
      const replies = (topic.replies || []).map((item: TalkThread) => this.toReply(item))
      this.setTopic(this.topicHtml, '', replies)
      this.subscribed = await this.api.subscribed(this.topicName)
    } catch (error) {
      this.error = (error as Error).message
      this.loading = false
    }
  }

  private toReply(item: TalkThread): TalkReplyItem {
    const reply = new TalkReplyItem()
    reply.id = item.id || ''
    reply.name = item.name || ''
    reply.html = item.html || ''
    reply.author = item.author || ''
    reply.timestamp = item.timestamp || ''
    reply.level = item.level || 1
    reply.replies = (item.replies || []).map((child: TalkThread) => this.toReply(child))
    return reply
  }

  setTopic(html: string, otherContent: string, replies: TalkReplyItem[]): void {
    this.topicHtml = html
    this.otherContent = otherContent
    this.source = replies
    this.loading = false
    this.error = ''
    this.expandAll(this.scrollTargetId.length > 0 ? true : this.expandDefault, false)
  }

  setQuery(value: string): void {
    this.query = value
    this.visibleReplies = this.flatten(this.source)
  }

  setSearch(active: boolean): void {
    this.searching = active
    if (!active) {
      this.query = ''
    } else {
      this.expandAll(true, false)
    }
  }

  expandAll(expand: boolean, persist: boolean = true): void {
    if (persist) {
      this.expandDefault = expand
      if (this.context) SettingsStore.write(this.context, 'talkTopicExpandAll', expand)
    }
    this.setExpanded(this.source, expand)
    this.visibleReplies = this.flatten(this.source)
  }

  toggleReply(id: string): void {
    const item = this.findReply(this.source, id)
    if (item) {
      item.isExpanded = !item.isExpanded
      this.visibleReplies = this.flatten(this.source)
    }
  }

  async toggleSubscription(): Promise<void> {
    try { this.subscribed = await this.api.setSubscription(this.pageTitle, this.topicName, !this.subscribed) }
    catch (error) { this.error = (error as Error).message }
  }

  async undo(): Promise<void> {
    if (this.undoRevisionId < 0) return
    try {
      await this.api.undo(this.pageTitle, this.undoRevisionId)
      this.undoRevisionId = -1
      await this.reload()
    } catch (error) { this.error = (error as Error).message }
  }

  hasNestedReplies(): boolean {
    return this.flattenAll(this.source).some((item: TalkReplyItem) => item.level > 1)
  }

  isFullyExpanded(): boolean {
    return this.query.length > 0 || this.visibleReplies.length === this.flattenAll(this.source).length
  }

  private setExpanded(items: TalkReplyItem[], expand: boolean): void {
    items.forEach((item: TalkReplyItem) => {
      if (item.level > 1) item.isExpanded = expand
      this.setExpanded(item.replies, expand)
    })
  }

  private flatten(items: TalkReplyItem[]): TalkReplyItem[] {
    const result: TalkReplyItem[] = []
    items.forEach((item: TalkReplyItem) => {
      result.push(item)
      if (item.isExpanded || this.query.length > 0) result.push(...this.flatten(item.replies))
    })
    return result
  }

  private flattenAll(items: TalkReplyItem[]): TalkReplyItem[] {
    const result: TalkReplyItem[] = []
    items.forEach((item: TalkReplyItem) => {
      result.push(item)
      result.push(...this.flattenAll(item.replies))
    })
    return result
  }

  private findReply(items: TalkReplyItem[], id: string): TalkReplyItem | undefined {
    for (const item of items) {
      if (item.id === id) return item
      const nested = this.findReply(item.replies, id)
      if (nested) return nested
    }
    return undefined
  }
}

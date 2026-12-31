import { SignalDatabase } from '../../persistence/SignalDatabase'

@ObservedV2
export class MyStoriesPage2ViewModel {
  @Trace stories: Array<{ id: string; label: string }> = []

  async load(): Promise<void> {
    const failed = await SignalDatabase.get().messages.hasFailedOutgoingStory()
    const stories: Array<{ id: string; label: string }> = [
      { id: 'my_story', label: 'My Story' },
    ]
    if (failed) {
      stories.push({ id: 'failed', label: 'Failed to send story update' })
    }
    this.stories = stories
  }
}
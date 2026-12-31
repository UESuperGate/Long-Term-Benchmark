export interface MyStoryRow {
  id: string;
  label: string;
  expiresLabel: string;
}

export class MyStoriesRepository {
  static async listMyStories(): Promise<MyStoryRow[]> {
    return [
      { id: 'my_story', label: 'My Story', expiresLabel: '24h' },
    ];
  }

  static storiesFeatureEnabled(): boolean {
    return true;
  }
}
import { Task } from '../../sdk/Sdk';
import { ModulesViewModel } from './ModulesViewModel';

export enum FeedConfigurationType {
  INTERESTS = 'INTERESTS',
  READING_HISTORY = 'READING_HISTORY',
  LANGUAGES = 'LANGUAGES'
}

export class FeedConfigurationItem {
  readonly type: FeedConfigurationType;
  readonly title: string;
  readonly description: string;

  constructor(type: FeedConfigurationType, title: string, description: string) {
    this.type = type;
    this.title = title;
    this.description = description;
  }
}

export class FeedConfigurationScreen {
  private readonly viewModel: ModulesViewModel;
  private readonly onInterestsClick: Task;
  private readonly onReadingHistoryClick: Task;
  private readonly onLanguagesClick: Task;

  constructor(
    viewModel: ModulesViewModel,
    onInterestsClick: Task = () => {},
    onReadingHistoryClick: Task = () => {},
    onLanguagesClick: Task = () => {}
  ) {
    this.viewModel = viewModel;
    this.onInterestsClick = onInterestsClick;
    this.onReadingHistoryClick = onReadingHistoryClick;
    this.onLanguagesClick = onLanguagesClick;
  }

  items(): FeedConfigurationItem[] {
    return this.viewModel.feedConfigurationItems();
  }

  clickItem(type: FeedConfigurationType): void {
    switch (type) {
      case FeedConfigurationType.INTERESTS:
        this.onInterestsClick();
        break;
      case FeedConfigurationType.READING_HISTORY:
        this.onReadingHistoryClick();
        break;
      case FeedConfigurationType.LANGUAGES:
        this.onLanguagesClick();
        break;
    }
  }
}

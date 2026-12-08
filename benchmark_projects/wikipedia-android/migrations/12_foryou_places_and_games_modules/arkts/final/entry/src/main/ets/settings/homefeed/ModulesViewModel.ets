import { WikipediaApp } from '../../WikipediaApp';
import { SettingsRepository } from '../SettingsRepository';
import { FeedConfigurationItem, FeedConfigurationType } from './FeedConfigurationScreen';

export class ModulesViewModel {
  hiddenModules(): string[] {
    return SettingsRepository.currentHiddenModules();
  }

  feedConfigurationItems(): FeedConfigurationItem[] {
    const hasTopics = WikipediaApp.getInstance().database.topicInterestDao().hasAnyTopics();
    return [
      new FeedConfigurationItem(
        FeedConfigurationType.INTERESTS,
        'Your interests',
        hasTopics ? 'Manage topics and articles' : 'Add interests'
      ),
      new FeedConfigurationItem(
        FeedConfigurationType.LOCATION,
        'Your location',
        'Update your location in Places to see articles nearby'
      ),
      new FeedConfigurationItem(
        FeedConfigurationType.READING_HISTORY,
        'Reading history',
        'Manage your reading history'
      ),
      new FeedConfigurationItem(
        FeedConfigurationType.LANGUAGES,
        'Languages',
        'Manage feed languages'
      )
    ];
  }

  toggleModuleVisibility(moduleKey: string, isVisible: boolean): void {
    if (isVisible) {
      SettingsRepository.removeHiddenModule(moduleKey);
    } else {
      SettingsRepository.addHiddenModule(moduleKey);
    }
  }
}

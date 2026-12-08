import { Cancellable, MainScheduler } from '../../../../sdk/Sdk';
import { EditPostRepository, GetPostTagsUseCase, UpdatePostTagsUseCase } from '../../PostTaxonomyUseCases';

export class PrepublishingTagsViewModel {
  private static readonly THROTTLE_DELAY: number = 500;

  private getPostTagsUseCase: GetPostTagsUseCase;
  private updatePostTagsUseCase: UpdatePostTagsUseCase;
  private mainScheduler: MainScheduler;

  private isStarted: boolean = false;
  private editPostRepository: EditPostRepository | null = null;
  private updateTagsJob: Cancellable | null = null;

  onNavigateToHome: (() => void) | null = null;

  constructor(
    getPostTagsUseCase: GetPostTagsUseCase,
    updatePostTagsUseCase: UpdatePostTagsUseCase,
    mainScheduler: MainScheduler,
  ) {
    this.getPostTagsUseCase = getPostTagsUseCase;
    this.updatePostTagsUseCase = updatePostTagsUseCase;
    this.mainScheduler = mainScheduler;
  }

  start(editPostRepository: EditPostRepository): void {
    this.editPostRepository = editPostRepository;
    if (this.isStarted) {
      return;
    }
    this.isStarted = true;
  }

  onTagsSelected(selectedTags: string): void {
    if (this.updateTagsJob !== null) {
      this.updateTagsJob.cancel();
    }
    this.updateTagsJob = this.mainScheduler.postDelayed(PrepublishingTagsViewModel.THROTTLE_DELAY, (): void => {
      if (this.editPostRepository !== null) {
        this.updatePostTagsUseCase.updateTags(selectedTags, this.editPostRepository);
      }
    });
  }

  onBackButtonClicked(): void {
    if (this.onNavigateToHome !== null) {
      this.onNavigateToHome();
    }
  }

  getPostTags(): string | null {
    if (this.editPostRepository === null) {
      return null;
    }
    return this.getPostTagsUseCase.getTags(this.editPostRepository);
  }

  onCleared(): void {
    if (this.updateTagsJob !== null) {
      this.updateTagsJob.cancel();
      this.updateTagsJob = null;
    }
  }
}

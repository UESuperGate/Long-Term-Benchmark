import { isNetworkAvailable } from '../../connectivity/WpNetworkAvailability';
import { taxonomyRepository } from '../../posts/repository/TaxonomyRepository';
import { SiteRecord } from '../../persistence/model/SiteRecord';
import { Tag } from '../model/SiteSettingsTagListPage/Tag';

@ObservedV2
export class SiteSettingsTagDetailPageViewModel {
  @Trace name: string = '';
  @Trace description: string = '';
  @Trace saving: boolean = false;
  @Trace errorKey: string = '';
  @Trace isNew: boolean = false;

  tagId: number = 0;
  site: SiteRecord | undefined = undefined;
  private dirty: boolean = false;

  load(site: SiteRecord | undefined, tag: Tag | undefined, isNew: boolean): void {
    this.site = site;
    this.isNew = isNew;
    if (tag !== undefined) {
      this.tagId = tag.id;
      this.name = tag.name;
      this.description = tag.description;
    }
  }

  onNameChanged(value: string): void {
    this.name = value;
    this.dirty = true;
  }

  onDescriptionChanged(value: string): void {
    this.description = value;
    this.dirty = true;
  }

  hasUnsavedChanges(): boolean {
    return this.dirty;
  }

  async saveOnBack(): Promise<boolean> {
    if (!this.dirty || this.site === undefined) {
      return true;
    }
    if (!isNetworkAvailable()) {
      this.errorKey = 'no_network_message';
      return false;
    }
    this.saving = true;
    try {
      if (this.isNew) {
        const created = await taxonomyRepository.createTag(this.site, this.name.trim(), this.description);
        this.tagId = created.id;
        this.isNew = false;
      } else {
        await taxonomyRepository.updateTag(this.site, this.tagId, this.name.trim(), this.description);
      }
      this.dirty = false;
      return true;
    } catch (e) {
      if (e instanceof Error && e.message === 'term_exists') {
        this.errorKey = 'error_tag_exists';
      } else {
        this.errorKey = 'site_settings_categories_request_failed_title';
      }
      return false;
    } finally {
      this.saving = false;
    }
  }

  async deleteWithNetworkCheck(): Promise<boolean> {
    if (!isNetworkAvailable()) {
      this.errorKey = 'no_network_message';
      return false;
    }
    if (this.site === undefined || this.isNew) {
      return true;
    }
    this.saving = true;
    try {
      await taxonomyRepository.deleteTag(this.site, this.tagId);
      return true;
    } catch (_e) {
      this.errorKey = 'site_settings_categories_request_failed_title';
      return false;
    } finally {
      this.saving = false;
    }
  }
}
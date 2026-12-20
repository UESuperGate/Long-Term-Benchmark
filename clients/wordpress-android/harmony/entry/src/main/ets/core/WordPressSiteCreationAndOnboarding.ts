// Ported from org.wordpress.android.{ui.sitecreation, ui.layoutpicker, ui.mlp, viewmodel.mlp, ui.quickstart, viewmodel.quickstart, ui.featureintroduction, ui.whatsnew, ui.about, ui.photopicker}
// Source boundary: WordPress-Android 23.6 (08547658c58a).

export interface LayoutCategorySummary {
  slug: string;
  title: string;
  emoji: string;
}

export interface SiteCreationRequest {
  segmentId: number;
  siteDesignSlug: string;
  siteTitle: string;
  domainName: string;
  dryRun: boolean;
}

export interface QuickStartTaskItem {
  taskId: string;
  title: string;
  taskType: 'customize' | 'grow';
  completed: boolean;
}

export function buildSiteCreationPayload(
  siteTitle: string,
  domainName: string,
  designSlug: string,
  segmentId: number = 0
): SiteCreationRequest {
  const cleanTitle = siteTitle.trim();
  const cleanDomain = domainName.trim().toLowerCase();
  if (!cleanDomain) {
    throw new Error('Choose a domain name for your new site');
  }
  return {
    segmentId,
    siteDesignSlug: designSlug.trim() || 'blank-canvas',
    siteTitle: cleanTitle || cleanDomain,
    domainName: cleanDomain,
    dryRun: false,
  };
}

export class QuickStartTracker {
  private tasks: QuickStartTaskItem[];

  constructor(tasks: QuickStartTaskItem[] = [
    { taskId: 'create_site', title: 'Create your site', taskType: 'customize', completed: true },
    { taskId: 'update_site_title', title: 'Name your site', taskType: 'customize', completed: false },
    { taskId: 'publish_post', title: 'Publish a post', taskType: 'grow', completed: false },
  ]) {
    this.tasks = tasks.slice();
  }

  completeTask(taskId: string): void {
    this.tasks.forEach((t: QuickStartTaskItem) => {
      if (t.taskId === taskId) {
        t.completed = true;
      }
    });
  }

  allTasks(): QuickStartTaskItem[] {
    return this.tasks.slice();
  }

  completionPercent(): number {
    if (!this.tasks.length) {
      return 100;
    }
    const done = this.tasks.filter((t: QuickStartTaskItem) => t.completed).length;
    return Math.round((done / this.tasks.length) * 100);
  }
}

export function togglePhotoPickerSelection(selectedIds: string[], id: string, maxItems: number = 10): string[] {
  if (selectedIds.includes(id)) {
    return selectedIds.filter((x: string) => x !== id);
  }
  if (selectedIds.length >= maxItems) {
    return selectedIds.slice();
  }
  return selectedIds.concat([id]);
}

export function appAboutMetadata(): Record<string, string> {
  return {
    versionName: '23.6-harmony',
    license: 'GPLv2',
    whatsNewTitle: 'What is New in WordPress',
  };
}

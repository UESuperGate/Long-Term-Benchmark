import { unifiedAboutRepository } from '../data/UnifiedAboutRepository';
import { i18n } from '@kit.LocalizationKit';
import { common } from '@kit.AbilityKit';

@ObservedV2
export class UnifiedAboutPageViewModel {
  @Trace version: string = '';
  @Trace legalOpen: boolean = false;
  @Trace shareText: string = '';
  private jetpackBuild: boolean = false;

  async start(jetpackBuild: boolean): Promise<void> {
    this.jetpackBuild = jetpackBuild;
    this.version = await unifiedAboutRepository.readAppVersion();
  }

  openLegal(): void { this.legalOpen = true; }
  closeLegal(): void { this.legalOpen = false; }

  async prepareShare(context: common.UIAbilityContext): Promise<void> {
    const appSlug = this.jetpackBuild ? 'jetpack' : 'wordpress';
    let locale = 'en';
    try {
      locale = i18n.System.getSystemLanguage();
    } catch (_e) {
      locale = 'en';
    }
    const template = await unifiedAboutRepository.fetchShareTemplate(appSlug, locale);
    const parts: string[] = [];
    if (template.message.length > 0) {
      parts.push(template.message);
    }
    if (template.link.length > 0) {
      parts.push(template.link);
    }
    this.shareText = parts.join('\n');
    if (this.shareText.length === 0) {
      this.shareText = template.link;
    }
    void context;
  }

  blogUrl(): string {
    return this.jetpackBuild ? 'https://jetpack.com/blog' : 'https://wordpress.org/news/';
  }

  contributeUrl(): string {
    return this.jetpackBuild ? 'https://automattic.com/work-with-us/' :
      'https://make.wordpress.org/mobile/handbook/';
  }
}
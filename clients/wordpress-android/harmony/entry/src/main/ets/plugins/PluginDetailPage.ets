import { PluginDetailPageViewModel } from './viewmodel/PluginDetailPageViewModel';
import { pluginStoreService } from './service/PluginStoreService';
import { pluginHtmlToPlain } from './util/PluginHtmlText';
import { SiteContextStore } from '../persistence/SiteContextStore';
import { SitePluginRecord, WpOrgPluginRecord } from './model/PluginRecords';
import { WpApiClientKind, WpApiRootResolver } from '../connectivity/WpApiRootResolver';
import { connection } from '@kit.NetworkKit';
import { promptAction } from '@kit.ArkUI';

export interface PluginDetailPageArgs {
  slug?: string;
  plugin_name?: string;
}

function isOnline(): boolean {
  try {
    return connection.getNetCapabilitiesSync(connection.getDefaultNetSync()) !== undefined;
  } catch (_e) {
    return true;
  }
}

@Builder
export function PluginDetailPageBuilder() {
  PluginDetailPage()
}

@ComponentV2
export struct PluginDetailPage {
  @Local private model: PluginDetailPageViewModel = new PluginDetailPageViewModel();
  @Local private wpOrg?: WpOrgPluginRecord = undefined;
  @Local private sitePlugin?: SitePluginRecord = undefined;
  @Local private activeToggle: boolean = false;
  @Local private autoupdateToggle: boolean = false;
  private pathStack: NavPathStack = new NavPathStack();
  private dirtyConfig: boolean = false;

  private sectionBody(html: string, fallback: ResourceStr): string {
    const plain = pluginHtmlToPlain(html);
    return plain.length > 0 ? plain : '';
  }

  private async reloadDetail(): Promise<void> {
    this.model.loading = true;
    const result = await pluginStoreService.loadPluginDetail(this.model.slug, this.model.pluginName);
    if (result.error !== undefined) {
      promptAction.showToast({ message: $r('app.string.plugin_not_found') });
      this.model.loading = false;
      return;
    }
    this.wpOrg = result.wpOrg;
    this.sitePlugin = result.site;
    if (this.sitePlugin !== undefined) {
      this.activeToggle = this.sitePlugin.isActive;
      this.autoupdateToggle = this.sitePlugin.isAutoUpdateEnabled;
      this.model.pluginName = this.sitePlugin.name;
    }
    this.model.loading = false;
  }

  private async flushConfigIfNeeded(): Promise<void> {
    if (!this.dirtyConfig || this.sitePlugin === undefined) {
      return;
    }
    const site = SiteContextStore.requireActiveSite();
    const err = await pluginStoreService.configurePlugin(site, this.model.pluginName, this.model.slug,
      this.activeToggle, this.autoupdateToggle);
    this.dirtyConfig = false;
    if (err !== undefined) {
      promptAction.showToast({ message: $r('app.string.plugin_configuration_failed') });
    }
  }

  @Builder
  private expandableSection(key: string, title: ResourceStr, html: string) {
    Column() {
      Row() {
        Text(title).layoutWeight(1)
        Text(this.model.expandedSection === key ? '▾' : '▸')
      }.width('100%').padding(12).onClick(() => {
        this.model.expandedSection = this.model.expandedSection === key ? '' : key;
      })
      if (this.model.expandedSection === key) {
        Text(this.sectionBody(html, title)).padding({ left: 12, right: 12, bottom: 12 })
      }
    }.width('100%')
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          Button('←').onClick(async () => {
            await this.flushConfigIfNeeded();
            this.pathStack.pop();
          })
          Text(this.wpOrg?.name ?? this.model.slug).layoutWeight(1).fontSize(18)
        }.width('100%').padding(8)

        if (this.model.loading) {
          LoadingProgress().width(48).height(48).margin(24)
        } else if (this.wpOrg !== undefined) {
          Scroll() {
            Column() {
              Image(this.wpOrg.iconUrl.length > 0 ? this.wpOrg.iconUrl : $r('app.media.plugin_placeholder'))
                .width(64).height(64).margin(12)
              Text(this.wpOrg.name).fontSize(20).fontWeight(FontWeight.Medium)
              Text(`${this.wpOrg.author}`).fontSize(14).opacity(0.7)
              if (this.wpOrg.bannerUrl.length > 0) {
                Image(this.wpOrg.bannerUrl).width('100%').height(120).objectFit(ImageFit.Cover)
              }
              Row() {
                Text($r('app.string.plugin_version')).fontSize(14)
                Text(this.wpOrg.version).fontSize(14).margin({ left: 8 })
                  .onClick(() => { this.model.showVersionDialog = true; })
              }.padding(12)

              this.expandableSection('desc', $r('app.string.plugin_description'), this.wpOrg.descriptionHtml)
              this.expandableSection('install', $r('app.string.plugin_installation'), this.wpOrg.installationHtml)
              this.expandableSection('changelog', $r('app.string.plugin_whatsnew'), this.wpOrg.changelogHtml)
              this.expandableSection('faq', $r('app.string.plugin_faq'), this.wpOrg.faqHtml)

              if (this.sitePlugin !== undefined) {
                Row() {
                  Text($r('app.string.plugin_detail_label_state_active')).layoutWeight(1)
                  Toggle({ type: ToggleType.Switch, isOn: $$this.activeToggle })
                    .onChange(async (on: boolean) => {
                      if (!isOnline()) {
                        this.activeToggle = !on;
                        promptAction.showToast({ message: $r('app.string.no_network_message') });
                        return;
                      }
                      const prev = this.activeToggle;
                      this.activeToggle = on;
                      const site = SiteContextStore.requireActiveSite();
                      const err = await pluginStoreService.configurePlugin(site, this.model.pluginName, this.model.slug,
                        on, this.autoupdateToggle);
                      if (err !== undefined) {
                        this.activeToggle = prev;
                        promptAction.showToast({ message: $r('app.string.plugin_configuration_failed') });
                      } else {
                        await this.reloadDetail();
                      }
                    })
                }.padding(12)
                if (WpApiRootResolver.resolveClientKind(SiteContextStore.requireActiveSite()) ===
                  WpApiClientKind.WPCOM_REST) {
                  Row() {
                    Text($r('app.string.plugin_detail_label_state_autoupdates')).layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: $$this.autoupdateToggle })
                      .onChange(async (on: boolean) => {
                        if (!isOnline()) {
                          this.autoupdateToggle = !on;
                          promptAction.showToast({ message: $r('app.string.no_network_message') });
                          return;
                        }
                        const prev = this.autoupdateToggle;
                        this.autoupdateToggle = on;
                        const site = SiteContextStore.requireActiveSite();
                        const err = await pluginStoreService.configurePlugin(site, this.model.pluginName,
                          this.model.slug, this.activeToggle, on);
                        if (err !== undefined) {
                          this.autoupdateToggle = prev;
                          promptAction.showToast({ message: $r('app.string.plugin_configuration_failed') });
                        } else {
                          await this.reloadDetail();
                        }
                      })
                  }.padding(12)
                }
                Button($r('app.string.plugin_needs_update')).onClick(async () => {
                  this.model.operationInFlight = true;
                  const site = SiteContextStore.requireActiveSite();
                  const err = await pluginStoreService.updatePlugin(site, this.model.pluginName, this.model.slug);
                  this.model.operationInFlight = false;
                  if (err !== undefined) {
                    promptAction.showToast({ message: $r('app.string.plugin_updated_failed') });
                  } else {
                    promptAction.showToast({ message: $r('app.string.plugin_updated_successfully') });
                    await this.reloadDetail();
                  }
                }).margin(8)
                Button($r('app.string.plugin_remove_dialog_title')).onClick(() => {
                  this.model.showRemoveDialog = true;
                }).margin(8)
              } else {
                Button($r('app.string.plugin_install')).onClick(async () => {
                  if (!isOnline()) {
                    promptAction.showToast({ message: $r('app.string.no_network_message') });
                    return;
                  }
                  this.model.operationInFlight = true;
                  const site = SiteContextStore.requireActiveSite();
                  const err = await pluginStoreService.installPlugin(site, this.model.slug);
                  this.model.operationInFlight = false;
                  if (err !== undefined) {
                    promptAction.showToast({ message: $r('app.string.plugin_installed_failed') });
                  } else {
                    promptAction.showToast({ message: $r('app.string.plugin_installed_successfully') });
                    await this.reloadDetail();
                  }
                }).margin(8)
              }

              if (this.model.operationInFlight) {
                LoadingProgress().width(32).height(32).margin(8)
              }
            }.width('100%')
          }.layoutWeight(1)
        }

        if (this.model.showVersionDialog && this.wpOrg !== undefined) {
          Column() {
            Text($r('app.string.plugin_info_version')).fontWeight(FontWeight.Medium)
            Text(this.wpOrg.version).margin({ bottom: 8 })
            Text($r('app.string.plugin_info_lastupdated'))
            Text(this.wpOrg.lastUpdated).margin({ bottom: 8 })
            Text($r('app.string.plugin_info_requires_version'))
            Text(this.wpOrg.requires).margin({ bottom: 8 })
            Button($r('app.string.ok')).onClick(() => { this.model.showVersionDialog = false; })
          }
          .padding(16)
          .backgroundColor('#EEFFFFFF')
          .width('90%')
        }

        if (this.model.showRemoveDialog) {
          Column() {
            Text($r('app.string.plugin_remove_dialog_title')).fontSize(18).fontWeight(FontWeight.Medium)
            Text($r('app.string.plugin_remove_dialog_message')).margin({ top: 8, bottom: 12 })
            Row() {
              Button($r('app.string.cancel')).onClick(() => { this.model.showRemoveDialog = false; })
              Button($r('app.string.ok')).onClick(async () => {
                this.model.showRemoveDialog = false;
                this.model.operationInFlight = true;
                const site = SiteContextStore.requireActiveSite();
                const err = await pluginStoreService.removePlugin(site, this.model.pluginName, this.model.slug);
                this.model.operationInFlight = false;
                if (err !== undefined) {
                  promptAction.showToast({ message: $r('app.string.plugin_remove_failed') });
                } else {
                  promptAction.showToast({ message: $r('app.string.plugin_removed_successfully') });
                  this.pathStack.pop();
                }
              })
            }
          }
          .padding(16)
          .backgroundColor('#EEFFFFFF')
          .width('90%')
        }
      }.width('100%').height('100%')
    }
    .hideTitleBar(true)
    .onReady(async (context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const args = context.pathInfo.param as PluginDetailPageArgs;
      if (args?.slug !== undefined) {
        this.model.slug = args.slug;
      }
      if (args?.plugin_name !== undefined) {
        this.model.pluginName = args.plugin_name;
      }
      await this.reloadDetail();
    })
    .onHidden(async () => {
      await this.flushConfigIfNeeded();
    })
  }
}
import { common } from '@kit.AbilityKit';
import { CallbackExplorePageOwner, ExploreInput, ExplorePageOwner } from '../integration/ExplorePageIntegration';
import { ExploreFeedStore } from '../model/ExploreFeedStore';

@Entry
@Component
struct Index {
  @State selectedTab: string = 'COMMUNITY';
  @State phase: string = 'idle';
  @State communityPhase: string = 'idle';
  @State liveStep: string = 'Ready';
  @State activeLanguage: string = 'en';
  @State homePreference: string = '';
  @State cardTitles: string[] = ['Ada_Lovelace'];
  @State communityCards: string[] = [];
  @State moduleKeys: string[] = ['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING'];
  private store?: ExploreFeedStore;
  private runtimeOwnerId: string = 'ExploreIndex:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private syncSurface(): void {
    const state = this.store?.currentState();
    const persistence = this.store?.currentPersistence();
    this.selectedTab = String(state?.['selectedTab'] ?? 'COMMUNITY');
    const fy = state?.['forYou'] as Record<string, Object> | undefined;
    this.phase = String(state?.['forYouPhase'] ?? fy?.['phase'] ?? 'idle');
    const comm = state?.['community'] as Record<string, Object> | undefined;
    this.communityPhase = String(comm?.['phase'] ?? state?.['communityPhase'] ?? 'idle');
    this.activeLanguage = String(state?.['activeLanguage'] ?? persistence?.['homeLanguage'] ?? 'en');
    this.homePreference = String(persistence?.['homePreference'] ?? '');
    const rawCommCards = comm?.['cards'];
    this.communityCards = Array.isArray(rawCommCards) ? (rawCommCards as string[]).slice() : [];
    const titles: string[] = [];
    const fyModules = fy?.['modules'];
    if (Array.isArray(fyModules)) {
      for (let i = 0; i < fyModules.length; i += 1) {
        const mod = fyModules[i] as Record<string, Object>;
        const cards = mod?.['cards'];
        if (Array.isArray(cards)) {
          for (let j = 0; j < cards.length; j += 1) {
            const c = String(cards[j]);
            if (!titles.includes(c)) {
              titles.push(c);
            }
          }
        }
      }
    }
    this.cardTitles = titles.length > 0 ? titles : ['Ada_Lovelace'];
  }

  private async chooseTab(tab: string): Promise<void> {
    this.liveStep = 'ui: selectHomeTab(' + tab + ')';
    await this.store?.selectHomeTab(tab);
    this.syncSurface();
  }

  createRuntimeOwner(): ExplorePageOwner {
    return new CallbackExplorePageOwner(
      async (context: common.UIAbilityContext, input: ExploreInput): Promise<void> => {
        this.store = await ExploreFeedStore.create(context, input);
        this.liveStep = 'mounted';
        this.syncSurface();
      },
      async (): Promise<void> => { await this.store?.recreateHomeSurface(); this.syncSurface(); },
      async (tab: string): Promise<void> => { await this.chooseTab(tab); },
      async (): Promise<void> => { await this.store?.retryCommunityLoad(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.retryCommunityLoadMore(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.resumeHomeSurface(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.finishInterestEditing(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.retryForYouLoad(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.confirmAllModulesOff(); this.syncSurface(); },
      (): Record<string, Object> => this.store?.currentState() ?? {},
      (): Record<string, Object> => this.store?.currentPersistence() ?? {},
      (): boolean => true,
      (): string => this.runtimeOwnerId,
      async (step: Record<string, Object>): Promise<void> => {
        await this.store?.applyFixtureStep(step);
        this.syncSurface();
      }
    );
  }

  build() {
    Column({ space: 8 }) {
      Text('Wikipedia Explore')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .width('100%')
      Text('Step: ' + this.liveStep)
        .fontSize(12)
        .fontColor('#2563EB')
        .width('100%')
      Row({ space: 8 }) {
        Button('Community')
          .id('home_tab_COMMUNITY')
          .fontSize(12)
          .height(34)
          .layoutWeight(1)
          .onClick(() => { void this.chooseTab('COMMUNITY'); })
        Button('For you')
          .id('home_tab_FOR_YOU')
          .fontSize(12)
          .height(34)
          .layoutWeight(1)
          .onClick(() => { void this.chooseTab('FOR_YOU'); })
      }
      .width('100%')

      Scroll() {
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            Button('Prefer Personalized')
              .id('home_pref_PERSONALIZED_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: chooseHomePreference(PERSONALIZED)';
                await this.store?.chooseHomePreference('PERSONALIZED');
                this.syncSurface();
              })
            Button('Prefer Community')
              .id('home_pref_COMMUNITY_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: chooseHomePreference(COMMUNITY)';
                await this.store?.chooseHomePreference('COMMUNITY');
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Button('Retry Community')
              .id('community_retry_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: retryCommunityLoad';
                await this.store?.retryCommunityLoad();
                this.syncSurface();
              })
            Button('Retry More')
              .id('community_inline_retry_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: retryCommunityLoadMore';
                await this.store?.retryCommunityLoadMore();
                this.syncSurface();
              })
            Button('Retry For You')
              .id('foryou_retry_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: retryForYouLoad';
                await this.store?.retryForYouLoad();
                this.syncSurface();
              })
          }
          .width('100%')

          if (this.communityCards.length > 0) {
            Text('Community: ' + this.communityCards.join(', '))
              .fontSize(12)
              .width('100%')
          }

          ForEach(this.cardTitles, (title: string) => {
            Row({ space: 8 }) {
              Text('Card: ' + title).fontSize(12).layoutWeight(1)
              Button('Hide ' + title)
                .id('hide_card_' + title + '_btn')
                .fontSize(12)
                .height(34)
                .onClick(async () => {
                  this.liveStep = 'ui: hideForYouCard(' + title + ')';
                  await this.store?.hideForYouCard(title);
                  this.syncSurface();
                })
            }
            .width('100%')
          }, (title: string) => title)

          Row({ space: 8 }) {
            Button('Customize interests')
              .id('open_interest_editor_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: openInterestEditor';
                await this.store?.openInterestEditor();
                this.syncSurface();
              })
            Button('Finish interests')
              .id('finish_interest_edit_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: finishInterestEditing';
                await this.store?.finishInterestEditing();
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Text('Interest: en:Ada_Lovelace').fontSize(12).layoutWeight(1)
            Button('Toggle Ada')
              .id('toggle_interest_en_Ada_Lovelace_btn')
              .fontSize(12)
              .height(34)
              .onClick(async () => {
                this.liveStep = 'ui: toggleInterestArticle(en:Ada_Lovelace)';
                await this.store?.toggleInterestArticle('en', 'Ada_Lovelace');
                this.syncSurface();
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Button('Disable modules')
              .id('disable_foryou_modules_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: disableForYouModules';
                await this.store?.disableForYouModules(['BASED_ON_INTEREST', 'BECAUSE_YOU_READ']);
                this.syncSurface();
              })
            Button('Confirm all off')
              .id('confirm_all_modules_off_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(async () => {
                this.liveStep = 'ui: confirmAllModulesOff';
                await this.store?.confirmAllModulesOff();
                this.syncSurface();
              })
          }
          .width('100%')

          ForEach(this.moduleKeys, (moduleKey: string) => {
            Row({ space: 8 }) {
              Text(moduleKey).fontSize(12).layoutWeight(1)
              Button('Toggle')
                .id('toggle_module_' + moduleKey + '_btn')
                .fontSize(12)
                .height(34)
                .onClick(async () => {
                  this.liveStep = 'ui: toggleForYouModule(' + moduleKey + ')';
                  await this.store?.toggleForYouModule(moduleKey, false);
                  this.syncSurface();
                })
            }
            .width('100%')
          }, (moduleKey: string) => moduleKey)

          Text(this.selectedTab + ' · ' + this.phase + ' · ' + this.communityPhase + ' · ' + this.activeLanguage)
            .fontSize(12)
            .width('100%')
        }
        .width('100%')
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(16)
  }
}

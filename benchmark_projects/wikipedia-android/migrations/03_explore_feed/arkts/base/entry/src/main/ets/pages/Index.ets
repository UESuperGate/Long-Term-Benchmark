import { common } from '@kit.AbilityKit';
import { CallbackExplorePageOwner, ExploreInput, ExplorePageOwner } from '../integration/ExplorePageIntegration';
import { LegacyExploreStore } from '../model/LegacyExploreStore';

@Entry
@Component
struct Index {
  @State selectedTab: string = 'COMMUNITY';
  @State phase: string = 'content';
  @State liveStep: string = 'Ready';
  @State moduleKeys: string[] = ['BASED_ON_INTEREST', 'BECAUSE_YOU_READ', 'CONTINUE_READING'];
  private store?: LegacyExploreStore;
  private runtimeOwnerId: string = 'ExploreIndex:' + String(Date.now());

  async aboutToAppear(): Promise<void> {
  }

  private syncSurface(): void {
    const state = this.store?.currentState();
    this.selectedTab = String(state?.['selectedTab'] ?? 'COMMUNITY');
    this.phase = String(state?.['forYouPhase'] ?? 'content');
  }

  createRuntimeOwner(): ExplorePageOwner {
    return new CallbackExplorePageOwner(
      async (context: common.UIAbilityContext, input: ExploreInput): Promise<void> => {
        this.store = await LegacyExploreStore.create(context, input);
        this.liveStep = 'mounted';
        this.syncSurface();
      },
      async (): Promise<void> => { await this.store?.recreateHomeSurface(); this.syncSurface(); },
      async (tab: string): Promise<void> => { await this.store?.selectHomeTab(tab); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.retryCommunityLoad(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.retryCommunityLoadMore(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.resumeHomeSurface(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.finishInterestEditing(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.retryForYouLoad(); this.syncSurface(); },
      async (): Promise<void> => { await this.store?.confirmAllModulesOff(); this.syncSurface(); },
      (): Record<string, Object> => this.store?.currentState() ?? {},
      (): Record<string, Object> => this.store?.currentPersistence() ?? {},
      (): boolean => false,
      (): string => this.runtimeOwnerId
    );
  }

  build() {
    Column({ space: 8 }) {
      Text('Wikipedia')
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
          .onClick(() => {
            this.selectedTab = 'COMMUNITY';
            this.liveStep = 'ui: selectHomeTab(COMMUNITY)';
            void this.store?.selectHomeTab('COMMUNITY');
          })
        Button('For you')
          .id('home_tab_FOR_YOU')
          .fontSize(12)
          .height(34)
          .layoutWeight(1)
          .onClick(() => {
            this.liveStep = 'ui: selectHomeTab(FOR_YOU)';
            void this.store?.selectHomeTab('FOR_YOU');
          })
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
              .onClick(() => {
                this.liveStep = 'ui: chooseHomePreference(PERSONALIZED)';
              })
            Button('Prefer Community')
              .id('home_pref_COMMUNITY_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: chooseHomePreference(COMMUNITY)';
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Button('Retry Community')
              .id('community_retry_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: retryCommunityLoad';
                void this.store?.retryCommunityLoad();
              })
            Button('Retry More')
              .id('community_inline_retry_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: retryCommunityLoadMore';
                void this.store?.retryCommunityLoadMore();
              })
            Button('Retry For You')
              .id('foryou_retry_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: retryForYouLoad';
                void this.store?.retryForYouLoad();
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Text('Card: Ada_Lovelace').fontSize(12).layoutWeight(1)
            Button('Hide Ada')
              .id('hide_card_Ada_Lovelace_btn')
              .fontSize(12)
              .height(34)
              .onClick(() => {
                this.liveStep = 'ui: hideForYouCard(Ada_Lovelace)';
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Button('Customize interests')
              .id('open_interest_editor_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: openInterestEditor';
              })
            Button('Finish interests')
              .id('finish_interest_edit_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: finishInterestEditing';
                void this.store?.finishInterestEditing();
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Text('Interest: en:Ada_Lovelace').fontSize(12).layoutWeight(1)
            Button('Toggle Ada')
              .id('toggle_interest_en_Ada_Lovelace_btn')
              .fontSize(12)
              .height(34)
              .onClick(() => {
                this.liveStep = 'ui: toggleInterestArticle(en:Ada_Lovelace)';
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Button('Disable modules')
              .id('disable_foryou_modules_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: disableForYouModules';
              })
            Button('Confirm all off')
              .id('confirm_all_modules_off_btn')
              .fontSize(12)
              .height(34)
              .layoutWeight(1)
              .onClick(() => {
                this.liveStep = 'ui: confirmAllModulesOff';
                void this.store?.confirmAllModulesOff();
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
                .onClick(() => {
                  this.liveStep = 'ui: toggleForYouModule(' + moduleKey + ')';
                })
            }
            .width('100%')
          }, (moduleKey: string) => moduleKey)

          Text(this.selectedTab + ' · ' + this.phase)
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

import { ModernPageTab } from '../core/ModernPagesList';
import { StatsMetricName, StatsPeriodPreset } from '../core/NewStatsStore';
import {
  MODERN_PAGES_ENABLED,
  NEW_STATS_ENABLED,
  SITE_PICKER_V2_ENABLED,
  UNIFIED_SUPPORT_ENABLED,
} from '../core/ProductProfile';

@Component
export struct ModernPagesView {
  @Prop currentTab: ModernPageTab = 'published';
  @Prop rowLabels: string[] = [];
  @Prop feedbackText: string = '';
  onSelectTab: (tab: ModernPageTab) => void = (_tab: ModernPageTab): void => {};

  build() {
    Column({ space: 10 }) {
      Text(MODERN_PAGES_ENABLED ? 'Pages' : 'Pages (Legacy)')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1A1A1A')

      if (MODERN_PAGES_ENABLED) {
        Row({ space: 6 }) {
          Button('Published')
            .id('wp-pages-tab-published')
            .height(32)
            .fontSize(12)
            .fontColor(this.currentTab === 'published' ? '#FFFFFF' : '#0073AA')
            .backgroundColor(this.currentTab === 'published' ? '#0073AA' : '#E5F2F8')
            .onClick(() => this.onSelectTab('published'))
          Button('Drafts')
            .id('wp-pages-tab-drafts')
            .height(32)
            .fontSize(12)
            .fontColor(this.currentTab === 'drafts' ? '#FFFFFF' : '#0073AA')
            .backgroundColor(this.currentTab === 'drafts' ? '#0073AA' : '#E5F2F8')
            .onClick(() => this.onSelectTab('drafts'))
          Button('Scheduled')
            .id('wp-pages-tab-scheduled')
            .height(32)
            .fontSize(12)
            .fontColor(this.currentTab === 'scheduled' ? '#FFFFFF' : '#0073AA')
            .backgroundColor(this.currentTab === 'scheduled' ? '#0073AA' : '#E5F2F8')
            .onClick(() => this.onSelectTab('scheduled'))
          Button('Trashed')
            .id('wp-pages-tab-trashed')
            .height(32)
            .fontSize(12)
            .fontColor(this.currentTab === 'trashed' ? '#FFFFFF' : '#0073AA')
            .backgroundColor(this.currentTab === 'trashed' ? '#0073AA' : '#E5F2F8')
            .onClick(() => this.onSelectTab('trashed'))
        }
        .width('100%')
      }

      if (this.feedbackText.length > 0) {
        Text(this.feedbackText)
          .fontSize(12)
          .fontColor('#50575E')
      }

      Column({ space: 6 }) {
        ForEach(this.rowLabels, (label: string, idx: number) => {
          Row() {
            Text(label)
              .fontSize(15)
              .fontColor('#1D2327')
              .layoutWeight(1)
            Text('›')
              .fontSize(16)
              .fontColor('#8C8F94')
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#F6F7F7')
          .borderRadius(8)
        }, (label: string, idx: number) => `${idx}:${label}`)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
export struct UnifiedSupportView {
  @Prop rowLabels: string[] = [];
  @Prop statusText: string = '';
  onAskBot: () => void = (): void => {};

  build() {
    Column({ space: 12 }) {
      Column({ space: 4 }) {
        Text(UNIFIED_SUPPORT_ENABLED ? 'Help & Support' : 'Support')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1D2327')
        Text(this.statusText)
          .fontSize(13)
          .fontColor('#50575E')
      }
      .width('100%')
      .padding(14)
      .backgroundColor('#F0F6FC')
      .borderRadius(10)
      .alignItems(HorizontalAlign.Start)

      if (UNIFIED_SUPPORT_ENABLED) {
        Button('Ask Support Bot')
          .id('wp-support-bot-send')
          .width('100%')
          .height(38)
          .fontColor('#FFFFFF')
          .backgroundColor('#0073AA')
          .onClick(() => this.onAskBot())

        Column({ space: 6 }) {
          ForEach(this.rowLabels, (label: string, idx: number) => {
            Row() {
              Text(label)
                .fontSize(14)
                .fontColor('#1D2327')
                .layoutWeight(1)
            }
            .width('100%')
            .padding(12)
            .backgroundColor('#F6F7F7')
            .borderRadius(8)
          }, (label: string, idx: number) => `${idx}:${label}`)
        }
        .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
export struct SitePickerView {
  @Prop sections: string[] = [];
  @Prop rows: string[] = [];
  @Prop pinnedText: string = '';
  onPinPrimary: () => void = (): void => {};

  build() {
    Column({ space: 12 }) {
      Text(SITE_PICKER_V2_ENABLED ? 'My Sites' : 'Choose Site')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1D2327')

      Text(this.pinnedText)
        .fontSize(13)
        .fontColor('#0073AA')
        .fontWeight(FontWeight.Medium)

      if (SITE_PICKER_V2_ENABLED) {
        Button('Pin Primary Blog')
          .id('wp-site-picker-pin')
          .height(36)
          .fontColor('#FFFFFF')
          .backgroundColor('#0073AA')
          .onClick(() => this.onPinPrimary())
      }

      ForEach(this.sections, (sec: string, idx: number) => {
        Text(sec)
          .fontSize(12)
          .fontColor('#50575E')
      }, (sec: string, idx: number) => `${idx}:${sec}`)

      Column({ space: 6 }) {
        ForEach(this.rows, (row: string, idx: number) => {
          Row() {
            Text(row)
              .fontSize(15)
              .fontColor('#1D2327')
              .layoutWeight(1)
            Text('Active')
              .fontSize(12)
              .fontColor('#0073AA')
          }
          .width('100%')
          .padding(12)
          .backgroundColor('#F6F7F7')
          .borderRadius(8)
        }, (row: string, idx: number) => `${idx}:${row}`)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

@Component
export struct NewStatsView {
  @Prop metric: StatsMetricName = 'views';
  @Prop period: StatsPeriodPreset = 'last_7_days';
  @Prop total: number = 0;
  @Prop views: number = 0;
  @Prop chartState: string = 'idle';
  @Prop locationsText: string = '';
  onSelectMetric: (metric: StatsMetricName) => void = (_metric: StatsMetricName): void => {};
  onSelectRegions: () => void = (): void => {};

  build() {
    Column({ space: 12 }) {
      Text(NEW_STATS_ENABLED ? 'Stats' : 'Jetpack Stats')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1D2327')

      Column({ space: 6 }) {
        Text(`Period: ${this.period}`)
          .fontSize(12)
          .fontColor('#50575E')
        Text(`${this.metric.toUpperCase()}: ${this.total}`)
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#0073AA')
        Text(`Views: ${this.views} · State: ${this.chartState}`)
          .fontSize(12)
          .fontColor('#50575E')
      }
      .width('100%')
      .padding(14)
      .backgroundColor('#F0F6FC')
      .borderRadius(10)
      .alignItems(HorizontalAlign.Start)

      if (NEW_STATS_ENABLED) {
        Row({ space: 8 }) {
          Button('Views')
            .id('wp-stats-metric-views')
            .height(34)
            .fontColor(this.metric === 'views' ? '#FFFFFF' : '#0073AA')
            .backgroundColor(this.metric === 'views' ? '#0073AA' : '#E5F2F8')
            .onClick(() => this.onSelectMetric('views'))
          Button('Visitors')
            .id('wp-stats-metric-visitors')
            .height(34)
            .fontColor(this.metric === 'visitors' ? '#FFFFFF' : '#0073AA')
            .backgroundColor(this.metric === 'visitors' ? '#0073AA' : '#E5F2F8')
            .onClick(() => this.onSelectMetric('visitors'))
          Button('Regions')
            .id('wp-stats-regions')
            .height(34)
            .fontColor('#0073AA')
            .backgroundColor('#E5F2F8')
            .onClick(() => this.onSelectRegions())
        }
      }

      if (this.locationsText.length > 0) {
        Text(this.locationsText)
          .fontSize(13)
          .fontColor('#1D2327')
          .padding(10)
          .width('100%')
          .backgroundColor('#F6F7F7')
          .borderRadius(8)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}

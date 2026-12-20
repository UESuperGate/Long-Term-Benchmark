import { MountedNewStatsPageOwner, NewStatsPageRuntime } from './NewStatsPageOwner';
interface Bucket { index: number; label: string; }
@Entry
@Component
struct Index {
  private owner: MountedNewStatsPageOwner = NewStatsPageRuntime.createOwner();
  private metrics: string[] = ['views', 'visitors', 'likes', 'comments', 'posts'];
  private periods: string[] = ['today', 'last_7_days', 'last_30_days'];
  @State metric: string = 'views';
  @State period: string = '';
  @State total: string = '';
  @State status: string = 'Loading';
  @State buckets: Bucket[] = [];
  aboutToAppear(): void { this.owner.waitUntilReady().then(() => this.sync()); }
  private sync(): void {
    const state = this.owner.currentState();
    this.metric = (state['displayedMetric'] ?? state['selectedMetric'] ?? 'views') as string;
    this.period = JSON.stringify(state['committedPeriod'] ?? state['period']);
    this.total = JSON.stringify(state['chartTotal'] ?? state['views'] ?? state['visibleViews'] ?? '');
    this.status = JSON.stringify(state['regions'] ?? state['chartState'] ?? state['initialChartState'] ?? 'loaded');
    const data = state['loadedPeriodData'] as Record<string, Object>;
    const rows = (state['currentPoints'] ?? state['points'] ?? data['points'] ?? []) as Record<string, Object>[];
    this.buckets = rows.map((row: Record<string, Object>, index: number): Bucket => { return { index: index, label: `${row['period']}: ${row[this.metric] ?? 0}${row['isUpcoming'] === true ? ' (upcoming)' : ''}` }; });
  }
  private event(key: string, value: Object): Record<string, Object> { const result: Record<string, Object> = {}; result[key] = value; return result; }
  private invoke(name: string, event: Record<string, Object>): void { this.owner.invoke(name, event).then(() => this.sync()); }
  build() {
    Column({ space: 10 }) {
      Text('Site statistics').fontSize(26).fontWeight(FontWeight.Bold)
      Text(this.period).fontSize(14)
      Text(`${this.metric}: ${this.total}`).fontSize(20)
      Row({ space: 3 }) {
        ForEach(this.metrics, (metric: string) => {
          Button(metric).fontSize(10).layoutWeight(1).id(`metric-${metric}`).onClick(() => this.invoke('selectMetric', this.event('metric', metric)))
        })
      }.width('100%')
      Row({ space: 3 }) {
        ForEach(this.periods, (period: string) => {
          Button(period).fontSize(10).layoutWeight(1).id(`period-${period}`).onClick(() => this.invoke('selectPeriod', this.event('period', period)))
        })
      }.width('100%')
      Row({ space: 3 }) {
        ForEach(this.buckets, (bucket: Bucket) => {
          Button(bucket.label).fontSize(10).layoutWeight(1).id(`bucket-${bucket.index}`).onClick(() => this.invoke('tapChartBucket', this.event('index', bucket.index)))
        }, (bucket: Bucket) => bucket.index.toString())
      }.width('100%')
      Row({ space: 5 }) {
        Button('Drill down').fontSize(12).id('drillIntoSelectedBucket').onClick(() => this.invoke('drillIntoSelectedBucket', {}))
        Button('Back').fontSize(12).id('navigateBackward').onClick(() => this.invoke('navigateBackward', {}))
        Button('Next').fontSize(12).id('navigateForwardAfterRestore').onClick(() => this.invoke('navigateForwardAfterRestore', {}))
      }
      Row({ space: 5 }) {
        Button('Refresh').fontSize(12).id('pullToRefresh').onClick(() => this.invoke('pullToRefresh', {}))
        Button('Retry cache').fontSize(12).id('retryBackgroundRevalidation').onClick(() => this.invoke('retryBackgroundRevalidation', {}))
        Button('Retry load').fontSize(12).id('retryLoad').onClick(() => this.invoke('retryLoad', {}))
      }
      Row({ space: 8 }) {
        Button('Countries').id('location-countries').onClick(() => this.invoke('selectLocationType', this.event('locationType', 'countries')))
        Button('Regions').id('location-regions').onClick(() => this.invoke('selectLocationType', this.event('locationType', 'regions')))
      }
      Text(this.status).fontSize(12)
    }.width('100%').height('100%').padding(18)
  }
}

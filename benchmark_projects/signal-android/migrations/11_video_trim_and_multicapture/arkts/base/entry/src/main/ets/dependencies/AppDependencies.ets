import {
  BackgroundExecutor,
  BlobStore,
  EnvironmentConfig,
  MainScheduler,
  MediaDecoder,
  PlatformUi,
  UploadService,
  WallClock
} from '../sdk/Sdk';

export class AppDependencyProvider {
  mainScheduler: MainScheduler;
  backgroundExecutor: BackgroundExecutor;
  clock: WallClock;
  blobStore: BlobStore;
  mediaDecoder: MediaDecoder;
  uploadService: UploadService;
  platformUi: PlatformUi;
  environmentConfig: EnvironmentConfig;

  constructor(
    mainScheduler: MainScheduler,
    backgroundExecutor: BackgroundExecutor,
    clock: WallClock,
    blobStore: BlobStore,
    mediaDecoder: MediaDecoder,
    uploadService: UploadService,
    platformUi: PlatformUi,
    environmentConfig: EnvironmentConfig
  ) {
    this.mainScheduler = mainScheduler;
    this.backgroundExecutor = backgroundExecutor;
    this.clock = clock;
    this.blobStore = blobStore;
    this.mediaDecoder = mediaDecoder;
    this.uploadService = uploadService;
    this.platformUi = platformUi;
    this.environmentConfig = environmentConfig;
  }
}

export class AppDependencies {
  private static provider: AppDependencyProvider | null = null;

  static init(provider: AppDependencyProvider): void {
    AppDependencies.provider = provider;
  }

  private static req(): AppDependencyProvider {
    if (AppDependencies.provider === null) {
      throw new Error('AppDependencies.init must be called before use');
    }
    return AppDependencies.provider;
  }

  static get mainScheduler(): MainScheduler { return AppDependencies.req().mainScheduler; }
  static get backgroundExecutor(): BackgroundExecutor { return AppDependencies.req().backgroundExecutor; }
  static get clock(): WallClock { return AppDependencies.req().clock; }
  static get blobStore(): BlobStore { return AppDependencies.req().blobStore; }
  static get mediaDecoder(): MediaDecoder { return AppDependencies.req().mediaDecoder; }
  static get uploadService(): UploadService { return AppDependencies.req().uploadService; }
  static get platformUi(): PlatformUi { return AppDependencies.req().platformUi; }
  static get environmentConfig(): EnvironmentConfig { return AppDependencies.req().environmentConfig; }
}

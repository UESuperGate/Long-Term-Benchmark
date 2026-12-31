@ObservedV2
export class SubmitDebugLogPageViewModel {
  @Trace searching: boolean = false
  @Trace viewOnly: boolean = false
  @Trace loading: boolean = false
  @Trace filterVerbose: boolean = true
  @Trace filterInfo: boolean = true
  @Trace searchPosition: string = '0 of 0'
  // TODO(data-layer): Replace with redacted log lines from debug log generator.
  @Trace logLines: string[] = [
    'INFO  SignalApp: Application started',
    'DEBUG Database: Schema version 222',
    'WARN  Network: Retry scheduled',
    'ERROR JobRunner: Transient failure'
  ]
}
import { RouteArgs } from '../model/RouteArgs'
import { SessionTarget, IncomingLink, CallTarget, RootAlert } from '../model/MainPage/Launch'
import { MigrationState } from '../../components/DefaultMigrationEntryPoint/DefaultMigrationEntryPointModels'

@ObservedV2
export class MainPageViewModel {
  // TODO(data-layer) Bind migration, session cache, FTUE and lock state at startup.
  @Trace migration: MigrationState = { migrationAction: 'Success' }
  @Trace alert?: RootAlert
  shakeEnabled: boolean = false
  sessions: SessionTarget[] = []
  locked: boolean = false
  private stack?: NavPathStack
  private current?: SessionTarget
  private pending?: IncomingLink
  private deferred?: IncomingLink
  private queued?: IncomingLink
  private rootSignature: string = ''

  attach(stack: NavPathStack): void {
    this.stack = stack
    if (stack.size() === 0 && this.migration.migrationAction === 'Success') {
      this.selectSession(this.sessions[0])
    }
    if (this.current?.isTokenValid && this.queued) {
      const link = this.queued
      this.queued = undefined
      this.handleLink(link)
    }
  }

  // SETTER-UNUSED: MainActivity.kt:76 observes MigrationPresenter; data layer supplies subsequent states.
  updateMigration(state: MigrationState): void {
    this.migration = state
    if (state.migrationAction === 'Success' && this.stack) {
      this.attach(this.stack)
    }
  }

  selectSession(session?: SessionTarget, loginParams?: Object): void {
    const stack = this.stack
    if (!stack) {
      return
    }
    const signature = session ? session.sessionId + ':' + session.isTokenValid + ':' + session.restored + ':' + session.ftueComplete : 'logged-out'
    if (this.rootSignature === signature && stack.size() > 0) return
    this.rootSignature = signature
    this.current = session
    stack.clear(false)
    if (!session || (session.isTokenValid && !session.restored)) {
      this.current = undefined
      stack.pushPathByName('OnboardingPage', { loginParams: loginParams } as RouteArgs, false)
    } else if (!session.isTokenValid) {
      stack.pushPathByName('SignedOutPage', { sessionId: session.sessionId } as RouteArgs, false)
    } else if (session.ftueComplete === true) {
      stack.pushPathByName('HomePage', { sessionId: session.sessionId } as RouteArgs, false)
    } else if (session.ftueComplete === false) {
      stack.pushPathByName('AnalyticsOptInPage', { sessionId: session.sessionId } as RouteArgs, false)
    }
    this.updateLock(this.locked)
    if (session?.isTokenValid && session.restored && this.queued) {
      const link = this.queued
      this.queued = undefined
      this.handleLink(link)
    }
  }

  updateLock(locked: boolean): void {
    this.locked = locked
    const stack = this.stack
    if (!locked && this.deferred) {
      const link = this.deferred
      this.deferred = undefined
      this.handleLink(link)
    }
    if (!stack || !locked) {
      return
    }
    if (stack.getAllPathName()[stack.size() - 1] !== 'PinUnlockPage') {
      stack.pushPathByName('PinUnlockPage', undefined)
    }
  }

  // TODO(data-layer) Feed external requests after resolving the incoming Want.
  handleLink(link: IncomingLink): void {
    if (!this.stack) {
      this.queued = link
      return
    }
    if (this.locked) {
      this.deferred = link
      return
    }
    if (!this.current?.isTokenValid) {
      return
    }
    if (this.sessions.length > 1) {
      this.pending = link
      this.stack?.pushPathByName('AccountSelectPage', {
        currentSessionId: this.current.sessionId,
        shareIntentData: link.shareIntentData,
        permalinkData: link.shareIntentData ? undefined : link
      } as RouteArgs)
    } else {
      this.openLink(link)
    }
  }

  accountSelected(session: SessionTarget): void {
    if (this.current?.sessionId === session.sessionId) {
      this.stack?.pop()
    } else {
      this.selectSession(session)
    }
    const link = this.pending
    this.pending = undefined
    if (link && session.isTokenValid && session.restored) {
      this.openLink(link)
    }
  }

  private openLink(link: IncomingLink): void {
    const stack = this.stack
    if (!stack) return
    if (link.shareIntentData) {
      stack.pushPathByName('SharePage', { shareIntentData: link.shareIntentData } as RouteArgs)
    } else if (link.userId) {
      stack.pushPathByName('UserProfilePage', { userId: link.userId } as RouteArgs)
    } else if (link.roomIdOrAlias) {
      if (stack.getAllPathName()[stack.size() - 1] === 'LoadingRoomPage') stack.pop()
      stack.pushPathByName('LoadingRoomPage', link)
    }
  }

  receiveCall(call: CallTarget): void {
    this.stack?.pushPathByName('IncomingCallPage', call)
  }

  joinCall(call: CallTarget): void {
    if (!this.locked) {
      this.stack?.pushPathByName('ElementCallPage', call)
    }
  }

  dismiss(): void {
    const old = this.alert
    this.alert = undefined
    old?.dismiss?.()
  }

  disableShake(): void {
    this.shakeEnabled = false
    this.dismiss()
  }

  report(): void {
    this.alert = undefined
    this.stack?.pushPathByName('BugReportPage', undefined)
  }
}

export const mainPageViewModel: MainPageViewModel = new MainPageViewModel()

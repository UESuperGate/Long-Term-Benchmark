import { SignedOutData } from '../model/SignedOutPage/SignedOutData'
import { common } from '@kit.AbilityKit'
import { preferences } from '@kit.ArkData'
import { mainPageViewModel } from './MainPageViewModel'

@ObservedV2
export class SignedOutPageViewModel {
  @Trace sessionId: string = ''
  @Trace appName: string = ''
  @Trace signInRequested: boolean = false

  load(data: SignedOutData): void {
    this.sessionId = data.sessionId ?? ''
    this.appName = data.appName ?? ''
  }
  signInAgain(context: common.UIAbilityContext): void {
    const index = mainPageViewModel.sessions.findIndex((session) => session.sessionId === this.sessionId)
    if (index < 0) return
    this.signInRequested = true
    mainPageViewModel.sessions.splice(index, 1)
    if (mainPageViewModel.sessions.length === 0) {
      preferences.getPreferences(context, 'vector_analytics').then(async (store) => {
        await store.clear()
        await store.flush()
      }).catch((error: Error) => console.error(`Could not reset analytics consent: ${error.message}`))
    }
    mainPageViewModel.selectSession(mainPageViewModel.sessions[0])
  }
}

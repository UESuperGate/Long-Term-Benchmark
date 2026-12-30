import { ErrorDialog } from '../../pages/components/ErrorDialog/ErrorDialog'
import { ElementUnsupportedAuthenticationErrorDialog } from '../../pages/components/ErrorDialog2/ErrorDialog2'
import { ErrorDialog3 } from '../../pages/components/ErrorDialog3/ErrorDialog3'
import { ElementUnauthorizedAccountProviderErrorDialog } from '../../pages/components/ErrorDialog4/ErrorDialog4'
import { ErrorDialog5 } from '../../pages/components/ErrorDialog5/ErrorDialog5'
import { ElementAccountAlreadyLoggedInErrorDialog } from '../../pages/components/ErrorDialog6/ErrorDialog6'
import { ErrorDialog7 } from '../../pages/components/ErrorDialog7/ErrorDialog7'
import { ElementProRequiredDialog } from '../../pages/components/ConfirmationDialog/ConfirmationDialog'
import { ElementSlidingSyncNotSupportedDialog } from '../../pages/components/SlidingSyncNotSupportedDialog/SlidingSyncNotSupportedDialog'

@ComponentV2
export struct ElementLoginModeOverlays {
  @Param dialog: string = ''
  @Param applicationName: string = ''
  @Param providerTitle: string = ''
  @Param applicationId: string = ''
  @Param userId: string = ''
  @Param message?: string = undefined
  @Event onClearError: () => void = () => {}
  @Event onLearnMore: () => void = () => {}
  @Event onOpenStore: (applicationId: string) => void = () => {}

  build() {
    if (this.dialog === 'ErrorDialog' || this.dialog === 'invalid') {
      ErrorDialog({ onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ErrorDialog2' || this.dialog === 'unsupported') {
      ElementUnsupportedAuthenticationErrorDialog({ onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ErrorDialog3' || this.dialog === 'error') {
      ErrorDialog3({ message: this.message, onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ErrorDialog4' || this.dialog === 'unauthorized') {
      ElementUnauthorizedAccountProviderErrorDialog({ applicationName: this.applicationName,
        providerTitle: this.providerTitle, onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ErrorDialog5' || this.dialog === 'accountCreationNotSupported') {
      ErrorDialog5({ onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ErrorDialog6' || this.dialog === 'accountAlreadyLoggedIn') {
      ElementAccountAlreadyLoggedInErrorDialog({ userId: this.userId,
        onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ErrorDialog7' || this.dialog === 'unknown') {
      ErrorDialog7({ onClearError: () => this.onClearError() })
    } else if (this.dialog === 'ConfirmationDialog' || this.dialog === 'elementPro') {
      ElementProRequiredDialog({ providerTitle: this.providerTitle,
        applicationId: this.applicationId, onOpenStore: (id: string) => this.onOpenStore(id),
        onDismiss: () => this.onClearError() })
    } else if (this.dialog === 'SlidingSyncNotSupportedDialog' || this.dialog === 'slidingSync') {
      ElementSlidingSyncNotSupportedDialog({ applicationName: this.applicationName,
        onLearnMoreClick: () => { this.onLearnMore(); this.onClearError() },
        onDismiss: () => this.onClearError() })
    }
  }
}

interface RegistrationPageParams {
  start_destination?: string;
  start_fresh?: boolean;
  next_intent?: Object;
}

@Builder
export function RegistrationPageBuilder() {
  RegistrationPage()
}

@ComponentV2
export struct RegistrationPage {
  build() {
    NavDestination() {
      Column() {
        LoadingProgress()
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.signal_colorPrimary'))
    .onReady((context: NavDestinationContext) => {
      const params = context.pathInfo.param as RegistrationPageParams | undefined;
      // TODO(data-layer): restore the registration back stack before selecting its route.
      // The Android start_destination is a Parcelable route and requires a typed adapter.
      context.pathStack.replacePathByName('WelcomePage', {
        start_fresh: params?.start_fresh,
        start_destination: params?.start_destination,
        next_intent: params?.next_intent
      });
    })
  }
}

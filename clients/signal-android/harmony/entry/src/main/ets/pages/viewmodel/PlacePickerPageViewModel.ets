@ObservedV2
export class PlacePickerPageViewModel {
  // TODO(data-layer): replace this state with map position and reverse geocoding.
  @Trace latitude: number = 51.4779;
  @Trace longitude: number = -0.0015;
  @Trace shortAddress: string = '';
  @Trace fullAddress: string = '';
  @Trace loading: boolean = true;
  @Trace sheetVisible: boolean = true;
}

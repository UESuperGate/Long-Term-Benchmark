import { Country } from './CountryCodes';

/** Holds country-picker result when NavPathStack does not surface pop params to the parent route. */
export class FindByCountryBridge {
  private static pending: Country | undefined;

  static setPending(country: Country): void {
    FindByCountryBridge.pending = country;
  }

  static consumePending(): Country | undefined {
    const value = FindByCountryBridge.pending;
    FindByCountryBridge.pending = undefined;
    return value;
  }
}
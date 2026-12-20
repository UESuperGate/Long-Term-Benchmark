export interface NormalizedProfileName {
  givenName: string;
  familyName: string;
  serializedName: string;
  joinedName: string;
  isCJKV: boolean;
  icuVersion: string;
}
export interface ProfileNameNativeApi {
  fromParts(given: string, family: string): NormalizedProfileName;
}
declare const api: ProfileNameNativeApi;
export default api;

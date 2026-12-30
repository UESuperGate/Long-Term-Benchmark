export interface ActivityTabCustomizationItem {
  key: string
  title: ResourceStr
  enabled: boolean
}

export interface ActivityTabCustomizationParams {
  haveAtLeastOneDonation?: boolean
  areGamesAvailable?: boolean
}

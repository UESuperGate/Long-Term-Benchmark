export interface DonationReminderParams {
  fromSettings?: boolean
  isFromSettings?: boolean
  userEnabled?: boolean
  currencySymbol?: string
  minimumAmount?: number
  maximumAmount?: number
  amountPresets?: number[]
  selectedAmount?: number
  selectedFrequency?: number
}

export interface DonationReminderResult {
  resultCode: number
  confirmed: boolean
}

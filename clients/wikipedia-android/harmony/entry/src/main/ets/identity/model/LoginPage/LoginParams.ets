export interface LoginParams {
  login_request_source?: string
  create_account_first?: boolean
  accountAuthenticatorResponse?: Object
  token?: string
}

export interface AccountResult {
  resultCode: number
  createAccountResultUsername?: string
  createAccountResultPassword?: string
}

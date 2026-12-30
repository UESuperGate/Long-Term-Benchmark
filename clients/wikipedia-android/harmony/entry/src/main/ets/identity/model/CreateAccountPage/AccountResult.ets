export interface AccountResult {
  resultCode: number
  createAccountResultUsername?: string
  createAccountResultPassword?: string
}

export interface AccountRequest {
  login_request_source?: string
}

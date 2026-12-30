export interface UserInformationData {
  username: string
  editCount: number
  registrationDate: string
}

export type UserInformationState = 'loading' | 'success' | 'error'

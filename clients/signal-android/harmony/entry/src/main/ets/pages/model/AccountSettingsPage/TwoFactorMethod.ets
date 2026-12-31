export enum TwoFactorMethodKind {
  AUTHENTICATOR_APP = 'AUTHENTICATOR_APP',
  PASSKEY = 'PASSKEY',
  OTHER = 'OTHER'
}

export class TwoFactorMethod {
  id: number
  kind: TwoFactorMethodKind
  name: string | null
  createdAt: number | null
  /** Display subtitle when metadata is available. */
  addedLabel: string | null

  constructor(
    id: number,
    kind: TwoFactorMethodKind,
    name: string | null,
    createdAt: number | null,
    addedLabel: string | null = null
  ) {
    this.id = id
    this.kind = kind
    this.name = name
    this.createdAt = createdAt
    this.addedLabel = addedLabel
  }

  key(): string {
    return `${this.kind}:${this.id}`
  }
}
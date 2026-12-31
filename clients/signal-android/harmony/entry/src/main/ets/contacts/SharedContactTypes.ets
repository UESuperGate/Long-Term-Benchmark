export interface SharedContactPhone {
  number: string;
  label: string;
  signal: boolean;
}

export interface SharedContactEmail {
  address: string;
  label: string;
}

export interface SharedContactAddress {
  lines: string[];
  label: string;
}

export interface SharedContactCard {
  displayName: string;
  organization?: string;
  avatarUri?: string;
  phones: SharedContactPhone[];
  emails: SharedContactEmail[];
  addresses: SharedContactAddress[];
  nickname?: string;
  note?: string;
  serviceId?: string;
  signalUser: boolean;
  recipientId?: string;
}

export function sharedContactFromRaw(raw: object | undefined): SharedContactCard | undefined {
  if (raw === undefined || raw === null) {
    return undefined;
  }
  const card = raw as Record<string, object | string | boolean | undefined>;
  const displayName = `${card.displayName ?? card.name ?? ''}`.trim();
  if (displayName.length === 0) {
    return undefined;
  }
  const phonesRaw = card.phones as SharedContactPhone[] | undefined;
  const emailsRaw = card.emails as SharedContactEmail[] | undefined;
  const addressesRaw = card.addresses as SharedContactAddress[] | undefined;
  return {
    displayName,
    organization: card.organization as string | undefined,
    avatarUri: card.avatarUri as string | undefined,
    phones: phonesRaw ?? [],
    emails: emailsRaw ?? [],
    addresses: addressesRaw ?? [],
    nickname: card.nickname as string | undefined,
    note: card.note as string | undefined,
    serviceId: card.serviceId as string | undefined,
    signalUser: card.signalUser === true,
    recipientId: card.recipientId as string | undefined,
  };
}
import { HttpReply } from './WordPress';

export interface JetpackConnection {
  available: boolean;
  connected: boolean;
  owner: boolean;
  account: string;
}

interface JetpackUser {
  login?: string;
  display_name?: string;
}

interface ConnectionData {
  code?: string;
  currentUser?: {
    isConnected?: boolean;
    isMaster?: boolean;
    wpcomUser?: JetpackUser;
  };
}

// FluxC 2.53.0 fetchJetpackUser reads the site's authenticated connection data.
export function jetpackConnection(reply: HttpReply): JetpackConnection {
  if (reply.status !== 404 && (reply.status < 200 || reply.status >= 300)) {
    throw new Error(`Could not load the Jetpack connection (HTTP ${reply.status}).`);
  }
  const data = JSON.parse(reply.body) as ConnectionData;
  if (reply.status === 404 && data?.code === 'rest_no_route') {
    return { available: false, connected: false, owner: false, account: '' };
  }
  const user = data?.currentUser;
  if (reply.status === 404 || !user || typeof user.isConnected !== 'boolean') {
    throw new Error('The site returned invalid Jetpack connection data.');
  }
  if (!user.isConnected) return { available: true, connected: false, owner: false, account: '' };
  const displayName = user.wpcomUser?.display_name;
  const login = user.wpcomUser?.login;
  return {
    available: true,
    connected: true,
    owner: user.isMaster === true,
    account: typeof displayName === 'string' && displayName.trim() ? displayName : typeof login === 'string' ? login : '',
  };
}

import { wpComRestClient } from '../../connectivity/WpComRestClient';
import { WpHttpTransport } from '../../connectivity/WpHttpTransport';
import { WpApiRootResolver } from '../../connectivity/WpApiRootResolver';
import { WpHttpMethod, WpHttpRequestOptions } from '../../connectivity/model/WpNetworkTypes';
import { parseApiError } from './AccountJsonMapper';

interface UsernameSuggestionsQuery {
  name: string;
}

interface UsernameSaveBody {
  username: string;
  action: string;
}

function stringQuery(): Record<string, string> {
  return {} as Record<string, string>;
}

export class UsernameChangeRepository {
  private readonly transport: WpHttpTransport = WpHttpTransport.getShared();

  async fetchSuggestions(name: string): Promise<string[]> {
    const query: UsernameSuggestionsQuery = { name: name.replace(/\s/g, '').toLowerCase() };
    const queryRecord = stringQuery();
    queryRecord.name = query.name;
    const url = WpApiRootResolver.wpComV2AbsolutePath('users/username/suggestions');
    const options: WpHttpRequestOptions = {
      method: WpHttpMethod.GET,
      url,
      query: queryRecord,
      attachLocale: true,
      maxRetries: 0
    };
    const response = await this.transport.execute(options);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error('suggestions_failed');
    }
    const json = JSON.parse(response.body) as Record<string, Array<string>>;
    return json['suggestions'] ?? [];
  }

  async saveUsername(username: string): Promise<string> {
    const body: UsernameSaveBody = { username, action: 'none' };
    const response = await wpComRestClient.postV1('me/username', body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw new Error(parseApiError(response.body) || 'save_failed');
    }
    const json = JSON.parse(response.body) as Record<string, string>;
    return json['username'] ?? username;
  }
}

export const usernameChangeRepository: UsernameChangeRepository = new UsernameChangeRepository();
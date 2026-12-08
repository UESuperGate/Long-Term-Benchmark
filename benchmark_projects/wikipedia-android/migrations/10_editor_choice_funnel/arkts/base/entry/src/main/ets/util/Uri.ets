/* A port of the parts of android.net.Uri used by the app: hierarchical URIs with an authority. */
export class Uri {
  scheme: string | null;
  authority: string | null;
  path: string;
  query: string | null;
  fragment: string | null;

  constructor(scheme: string | null, authority: string | null, path: string, query: string | null, fragment: string | null) {
    this.scheme = scheme;
    this.authority = authority;
    this.path = path;
    this.query = query;
    this.fragment = fragment;
  }

  static parse(text: string): Uri {
    let rest = text;
    let fragment: string | null = null;
    const hash = rest.indexOf('#');
    if (hash >= 0) {
      fragment = decodeURIComponent(rest.substring(hash + 1));
      rest = rest.substring(0, hash);
    }
    let query: string | null = null;
    const question = rest.indexOf('?');
    if (question >= 0) {
      query = rest.substring(question + 1);
      rest = rest.substring(0, question);
    }
    let scheme: string | null = null;
    const colon = rest.indexOf(':');
    if (colon > 0 && rest.indexOf('/') > colon) {
      scheme = rest.substring(0, colon);
      rest = rest.substring(colon + 1);
    }
    let authority: string | null = null;
    if (rest.startsWith('//')) {
      rest = rest.substring(2);
      const slash = rest.indexOf('/');
      authority = slash < 0 ? rest : rest.substring(0, slash);
      rest = slash < 0 ? '' : rest.substring(slash);
    }
    return new Uri(scheme, authority, decodeURIComponent(rest), query, fragment);
  }

  getQueryParameter(key: string): string | null {
    if (this.query === null) {
      return null;
    }
    for (const part of this.query.split('&')) {
      const eq = part.indexOf('=');
      const name = eq < 0 ? part : part.substring(0, eq);
      if (decodeURIComponent(name) === key) {
        return eq < 0 ? '' : decodeURIComponent(part.substring(eq + 1).replace(new RegExp('\\+', 'g'), ' '));
      }
    }
    return null;
  }

  /** `uri.buildUpon().scheme(scheme).build()` */
  withScheme(scheme: string): Uri {
    return new Uri(scheme, this.authority, this.path, this.query, this.fragment);
  }

  toString(): string {
    let text = '';
    if (this.scheme !== null) {
      text += this.scheme + ':';
    }
    if (this.authority !== null) {
      text += '//' + this.authority;
    }
    text += this.path;
    if (this.query !== null) {
      text += '?' + this.query;
    }
    if (this.fragment !== null) {
      text += '#' + this.fragment;
    }
    return text;
  }
}

/** android.content.Intent, reduced to view intents. */
export class Intent {
  static readonly ACTION_VIEW: string = 'android.intent.action.VIEW';
  static readonly ACTION_MAIN: string = 'android.intent.action.MAIN';
  static readonly CATEGORY_LAUNCHER: string = 'android.intent.category.LAUNCHER';
  action: string;
  data: Uri | null;
  categories: string[];

  constructor(action: string, data: Uri | null, categories: string[] = []) {
    this.action = action;
    this.data = data;
    this.categories = categories;
  }
}

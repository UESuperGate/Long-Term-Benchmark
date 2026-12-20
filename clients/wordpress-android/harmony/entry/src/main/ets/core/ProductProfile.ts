// The 23.6 app does not expose the Jetpack REST connection screen.
// Shared snapshots for 26.8 and later can enable the entry when configured.
export const JETPACK_REST_CONNECTION: boolean = false;

// Enables the account domain list when a release profile supplies an authenticated service bridge.
export const ACCOUNT_DOMAIN_DIRECTORY_ROUTE: string = '';
// The 23.6 Jetpack directory preceded the search and purchase navigation in 23.7.
export const LEGACY_ACCOUNT_DOMAIN_DIRECTORY: boolean = false;

// Explicit test assembly only. Production authentication never reads ambient
// plaintext fixtures from the device temporary directory or a site's uploads.
export const TEST_APPLICATION_PASSWORD_INPUT: boolean = false;

// App credentials are supplied by the release assembly, like upstream AppSecrets.
// Independent controlled profiles provide their own declared test configuration.
export const CLOUD_CLIENT_ID: string = '';
export const CLOUD_CLIENT_SECRET: string = '';
export const CLOUD_AUTH_PROTOCOL: 'fluxc-2.53.0'|'fluxc-2.55.1' = 'fluxc-2.55.1';
export const CLOUD_STATS_VARIANT: 'wordpress'|'jetpack' = 'wordpress';
export const CLOUD_LOGIN_ENDPOINT: string = 'https://wordpress.com/wp-login.php?action=login-endpoint';
export const CLOUD_TOKEN_ENDPOINT: string = 'https://public-api.wordpress.com/oauth2/token';
export const CLOUD_API_ORIGIN: string = 'https://public-api.wordpress.com';

export const READER_CSS_BASE_URL:string='https://wordpress.com/calypso/reader-mobile.css';
export const READER_SOURCE_VERSION:'23.6'|'23.7'='23.7';
export const TEST_READER_DOM_TRACE:boolean=false;
export const TEST_READER_MEDIA_ORIGIN:string='';
export const TEST_READER_MEDIA_PROXY:string='';
export const TEST_READER_MEDIA_CA_PEM:string='';
export const MODERN_PAGES_ENABLED:boolean=false;
export const UNIFIED_SUPPORT_ENABLED:boolean=false;
export const SITE_PICKER_V2_ENABLED:boolean=false;
export const NEW_STATS_ENABLED:boolean=false;

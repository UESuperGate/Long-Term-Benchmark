/** Legacy RestClientUtils socket timeout. WordPress-Android/libs/networking/.../RestClientUtils.java:46 */
export const WP_REST_TIMEOUT_MS: number = 30000;

/** wordpress-rs OkHttp connect timeout. WpRsOkHttpTimeouts.kt:6 */
export const WP_RS_CONNECT_TIMEOUT_MS: number = 30000;

/** wordpress-rs OkHttp read timeout. WpRsOkHttpTimeouts.kt:7 */
export const WP_RS_READ_TIMEOUT_MS: number = 60000;

/** wordpress-rs OkHttp write timeout. WpRsOkHttpTimeouts.kt:8 */
export const WP_RS_WRITE_TIMEOUT_MS: number = 60000;

/** RestClientUtils GET retries. RestClientUtils.java:56 */
export const WP_REST_MAX_RETRIES_GET: number = 3;

/** RestClientUtils POST retries. RestClientUtils.java:51 */
export const WP_REST_MAX_RETRIES_POST: number = 0;

/** RestClientUtils backoff multiplier. RestClientUtils.java:61 */
export const WP_REST_BACKOFF_MULT: number = 2;

/**
 * WPCom REST V2 base (rest-1.0.8 AAR + AppInitializer).
 * .hometrans/specs/_shared/common.md
 */
export const WPCOM_PUBLIC_API_V1_BASE: string = 'https://public-api.wordpress.com/rest/v1/';
/** WP.com REST v1.1 — AccountRestClient, CloseAccountRestClient */
export const WPCOM_PUBLIC_API_V1_1_BASE: string = 'https://public-api.wordpress.com/rest/v1.1/';

export const WPCOM_PUBLIC_API_V2_BASE: string = 'https://public-api.wordpress.com/wpcom/v2/';
export const WPCOM_PUBLIC_API_V3_BASE: string = 'https://public-api.wordpress.com/wpcom/v3/';

/** WP.com REST v1.1 root used by media list/upload/delete. MediaRestClient.java:313 */
export const WPCOM_OAUTH_AUTHORIZE_URL: string = 'https://public-api.wordpress.com/oauth2/authorize';
export const WPCOM_OAUTH_TOKEN_URL: string = 'https://public-api.wordpress.com/oauth2/token';

/** Legacy WP.com REST v1.1 base used by notifications endpoints. */
export const WPCOM_PUBLIC_API_V11_BASE: string = 'https://public-api.wordpress.com/rest/v1.1/';

export const WPCOM_PUBLIC_API_V1_2_BASE: string = 'https://public-api.wordpress.com:443/rest/v1.2/';

export const WPCOM_V2_PATH_PREFIX: string = '/wpcom/v2';
export const WPCOM_V3_PATH_PREFIX: string = '/wpcom/v3';

export const LOCALE_QUERY_PARAM: string = 'locale';
export const UNDERSCORE_LOCALE_QUERY_PARAM: string = '_locale';

export const HTTP_HEADER_USER_AGENT: string = 'User-Agent';
export const HTTP_HEADER_AUTHORIZATION: string = 'Authorization';
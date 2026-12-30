# Workspace gateway for WordPress 27.6

The five-feature workspace runs a local editorial workspace by default. Long-press the existing-site action on the welcome page or open Workspace from My Site. Local registration and ticket confirmation affect only this private workspace. The existing authenticated cloud, self-hosted editor and Reader routes keep their own transports.

## Configuration

Provision a UTF-8 file named `wp-gateway.json` under the app's private `filesDir` with a trusted HTTPS endpoint and an authorized account. Use a short-lived session token supplied by the deployment, never a bundled credential. The token is optional for a gateway using other access controls. The app does not provision OAuth or refresh this token.

```json
{"endpoint":"https://gateway.example.org/wp/v1","accountId":"editor_42","token":"REPLACE_FROM_DEPLOYMENT"}
```

Restart the app after changing configuration. Removing this file selects the separate offline store. Each endpoint/account pair has its own snapshot. Do not include a trailing slash, query, fragment or embedded credentials. Invalid settings and remote failures are surfaced. No rejected operation is retried against local data.

## Protocol

Each call posts JSON to `{endpoint}/{operation}`. Headers include `X-WP-Account`, `X-WP-Site`, `X-WP-Local` and optional bearer authorization. Site and local IDs are decimal numbers and both are zero for site enumeration. Authenticate the account before accepting a scope and check capabilities on each call. Return a 2xx JSON envelope only after confirming the operation. The client checks operation and all three scope fields. For example, a successful empty page list has this shape.

```json
{"operation":"listPages","scope":{"accountId":"editor_42","siteId":101,"localId":1},"result":{"items":[],"nextCursor":null}}
```

The schemas live in `entry/src/main/ets/core/MigrationContract.ts`. Any failed or unconfirmed write must return an error. No redirect is expected. Native requests use 10 s connect and 20 s read timeouts, with a 4 MiB response limit.

|Operation|Body fields|Result|
|---|---|---|
|listSites|empty object|SiteRecord[]|
|listPages|status, query, cursor|PageSlice|
|mutatePage|id, action|PageRecord|
|listConversations|empty object|ConversationRecord[]|
|createTicket|body, logs, diagnostics|ConversationRecord|
|fetchStats|window, card|StatsRecord|
|listDomains|empty object|DomainRecord[]|
|searchDomains|query|DomainSuggestion[]|
|registerDomain|DomainDraft fields|DomainRecord|
|setPrimaryDomain|domain|DomainRecord|

The app stores drafts, logs and preferences in private files. The gateway must implement authorization, authoritative pricing, DNS, billing, transaction reconciliation and any upstream API translation. Direct WordPress.com endpoints do not implement this envelope. For a host example of all ten operations see `tests/provider.test.cjs`. The loopback test in `tests/transport.test.cjs` substitutes Node HTTP for the native network stack. It does not verify device TLS or real service access.

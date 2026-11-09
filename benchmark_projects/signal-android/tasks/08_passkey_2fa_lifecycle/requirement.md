# Passkey two-factor lifecycle

Implement Signal's passkey-based second-factor lifecycle for numberless accounts.

The account settings flow must start a WebAuthn registration ceremony, expose the exact service-provided creation parameters, handle provider cancellation and provider/service failures, finish registration with the provider's attestation and client-data payload, and route a successful credential to naming. The verification flow must choose correctly among authenticator-app and passkey methods, fetch a fresh passkey challenge when selected, verify the assertion, persist successful verification, and recover without marking verification on rejection. Phone-numberless users with known methods must also receive the released first-verification reminder after 14 days while respecting the one-week snooze.

Do not special-case evaluator case IDs. Keep service/provider behavior behind explicit external boundaries and preserve ordinary account-setting navigation.

# Data Model: LNbits 1.7.x Compatibility

This feature is client-side; "entities" are in-memory/stored client state and
API value objects. No database migration on the server.

## AuthenticatedSession

Represents a real LNbits session.

| Field | Type | Storage | Rules |
|---|---|---|---|
| `token` | String (JWT) | `flutter_secure_storage` | Must come from `access_token`; never synthesized |
| `userId` | String | secure storage | From JWT/response when available, otherwise username |
| `username` | String | secure storage | Used for UI and preferred-wallet lookup |
| `serverUrl` | String | secure storage | Normalized, no trailing slash |
| `loginTime` | DateTime | secure storage | Existing 5-day local expiry, but server validation wins |

**Transitions**:

- `unauthenticated → authenticated` only with a real token.
- `unauthenticated → pendingTwoFactor` on `two_factor_required`.
- `authenticated → unauthenticated` on an explicit `401`, a `422` that rejects
  the session credential, a `403` caused by `accountDisabled`, or on user
  logout. A `422` for an invalid amount or other field validation is not a
  session revocation, and neither is a generic `403` for insufficient
  permissions.
- On network/timeout/5xx: stay `authenticated` (degraded validation).

## TwoFactorChallenge

Short-lived, memory-only value.

| Field | Type | Rules |
|---|---|---|
| `token` | String | Parsed from `Set-Cookie: two_factor_challenge=...`; never persisted |
| `enrollmentRequired` | bool | From response body |
| `expiresAt` | DateTime | Now + 5 min (server cookie max-age) |
| `attempts` | int | UI retry counter; no unlimited retries |

**Transitions**: `issued → verifying → (authenticated | expired | failed)`.
Keep the challenge after a `401` caused by an invalid code so the user can
retry; discard it only on success, challenge expiry/invalidation, or leaving the
flow. `enrollmentRequired` routes to `setup → confirm`; otherwise `verify`.

## ApiError

Normalized failure produced by the shared API layer.

| Kind | Trigger | User outcome |
|---|---|---|
| `unauthenticated` | 401 | invalid credentials / re-login |
| `forbidden` | 403 generic | permission denied |
| `registrationDisabled` | 403 + "Account creation is disabled." | ask operator/invite |
| `accountDisabled` | 403 + "Account access is disabled." or "User not allowed." | account disabled |
| `walletKeyStale` | 404 on key-authenticated wallet endpoint | recover once |
| `rateLimited` | 429 | wait and retry |
| `validation` | 422 / 400 validation | show corrected field |
| `serverError` | 5xx/520 | server unavailable, retry |
| `network` | timeout/connection error | check connection |
| `unknown` | anything else | generic, log detail |

Fields: `kind`, `statusCode`, `detail` (server `detail` when present), `endpoint`
(context used to classify stale keys). `PaymentError` remains separate.

## ServerInfo

Best-effort diagnostics.

| Field | Type | Storage | Rules |
|---|---|---|---|
| `version` | String? | `SharedPreferences` per server | From `GET /api/v1/status` |
| `checkedAt` | DateTime? | `SharedPreferences` | One check per session |
| `reachable` | bool | memory | Never blocks startup |

## WalletCredentials

Existing `WalletInfo` plus recovery metadata (no secret duplication).

| Field | Type | Rules |
|---|---|---|
| `id` | String | Stable identity; preferred wallet matched by id |
| `name` | String | Display |
| `adminKey` | String | Secure storage; used only for admin operations |
| `inKey` | String | Secure storage; preferred for read-only operations |
| `balanceMsat` | int | Refreshed from server |

**Transitions on stale-key candidate**:

1. Operation with key → 404 classified `walletKeyStale`.
2. `reloadWallets()` via JWT → replace list, preserve primary if id still exists.
3. Retry original operation once.
4. If it fails again → surface localized recovery message, keep credentials.

No local credential deletion. No unbounded loop.

## SavedUser (migrated in #129)

Legacy `UserCredentialsService` record: `username`, `serverUrl`, `passwordHash`
(base64 of `password||hash`), `salt`, `rememberPassword`.

**Migration (#129)**: stop writing passwords to `SharedPreferences` and remove
custom base64 encoding and `master_encryption_key`. Migrate non-secret
identities (`username`, `serverUrl`, `rememberPassword`, timestamps) into
`saved_accounts_v2`, migrate valid opt-in passwords (`remember_password == 1`)
into `FlutterSecureStorage` (Android Keystore / `EncryptedSharedPreferences`,
iOS Keychain), and permanently delete `saved_users_list` and
`master_encryption_key` at startup/session restore without touching the 5-day
session token or wallet keys. Keep opt-in "Remember password" backed
exclusively by `FlutterSecureStorage`, alongside native OS Autofill hints.

## Entity relationships

```text
AuthenticatedSession 1 ── * WalletCredentials (via server + account)
AuthenticatedSession 1 ── 0..1 TwoFactorChallenge (only before authentication)
AuthenticatedSession 1 ── 0..1 ServerInfo (per account/server)
ApiError              * ── 1 operation (endpoint context)
```

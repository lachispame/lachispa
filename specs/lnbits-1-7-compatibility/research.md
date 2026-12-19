# Research: LNbits 1.7.x Compatibility

**Date**: 2026-12-10

**Sources**: LNbits
[`v1.7.1`](https://github.com/lnbits/lnbits/tree/v1.7.1) source, GitHub issues
#121–#131, and the current LaChispa code on `main` (`v0.5.0+6`).

## Decision 1 — Single login endpoint

**Decision**: Use only `POST /api/v1/auth` with `{username, password}`.

**Evidence**:

- `lnbits/core/views/auth_api.py:148` registers `POST /api/v1/auth`.
- `POST /api/v1/auth/usr` exists but authenticates by **account id**. It rejects
  admin accounts, and rejects every login when the `user_id_only` method is
  disabled; it is not a general password-account endpoint.
- `/auth/login`, `/login` and `/usermanager/api/v1/auth` do not exist.
- The current client probes six endpoints and a preflight `GET
  /api/v1/wallets` (`lib/services/auth_service.dart:60-157`).

**Why**: One request in the happy path, no masked 403/429 errors, no dead
endpoints. The endpoint exists in 1.6.x and 1.7.x.

**Alternatives rejected**: Keeping the fallback chain for "old servers" adds
latency and hides the real error; 1.6.x already supports `/api/v1/auth`.

## Decision 2 — 2FA contract and challenge handling

**Decision**: Treat a 200 without `access_token` as an explicit 2FA state, never
as a session. Read `two_factor_challenge` from `Set-Cookie` in one place, keep it
in memory only, and send it as `Authorization: Bearer <challenge>` to
`/api/v1/auth/2fa/*`.

**Evidence**:

- `auth_api.py:868-889`: when 2FA is enabled/mandatory, `_login_response`
  returns `{"two_factor_required": true, "enrollment_required": <bool>}` with
  HTTP 200 and sets the `two_factor_challenge` cookie (max-age 300, httponly).
- `two_factor_api.py`: router prefix `/api/v1/auth/2fa`; `two_factor_identity`
  accepts the token from `Authorization: Bearer`, the challenge cookie, or the
  access-token cookie.
- Endpoints: `GET /status`, `POST /setup` (`{secret, uri}`), `POST /confirm`
  (`{code}` → access token + `recovery_codes`), `POST /verify` (`{code}` →
  access token), `POST /recovery`, `POST /recovery/acknowledge`,
  `DELETE ""` (disable).
- `_auth_success_response` (`auth_api.py:714-745`) returns
  `{"access_token", "token_type"}` and only includes `recovery_codes` when
  provided.

**Why manual parsing**: Dio does not persist cookies by default. Adding
`dio_cookie_manager` + `cookie_jar` is a new dependency for one short-lived
value that is explicitly accepted as a Bearer token. Manual parsing is contained
in `AuthService` and testable.

**Rules**: Challenge is ephemeral (5 min), never written to storage. Keep it
after a `401` caused by an invalid code so the user can retry; discard it only
on success, challenge expiry/invalidation, or leaving the flow.
`enrollment_required` starts `setup → confirm`; otherwise `verify`.

## Decision 3 — Registration is closed by default

**Decision**: Stop the signup chain on the first explicit 403 from
`POST /api/v1/auth/register` and select the localized explanation from the
response `detail` (public registration disabled vs. username/password
registration disabled). Only continue on 404/405 for genuinely old servers.

**Evidence**:

- `auth_api.py:462-468`: `403 "Account creation is disabled."` when
  `settings.new_accounts_allowed` is false (the 1.7 default via migration
  `m056`), and `403 "Register by 'Username and Password' not allowed."` when
  that auth method is disabled.
- `api.py:84-92`: `POST /api/v1/account` also returns 403 unless
  `anonimous_account_creation_allowed`.
- Current client (`auth_service.dart:360-420`) overwrites `lastError` across
  five endpoints, ending with the 404 from `/api/v1/users`.

**Operator policy**: Do not change server settings from the app; explain the
policy and suggest an invitation or web-created account.

**Rules**: Remove the preflight `GET /api/v1/wallets` from `signup()`
(`lib/services/auth_service.dart:312`) as part of the same change, so a closed
registration `403` completes in a single request instead of two.

## Decision 4 — Session revocation vs transient failure

**Decision**: Only an explicit auth rejection clears the session token. 5xx,
timeouts, and connection errors keep the session and show a retry path.

**Evidence**:

- `AuthProvider.initialize` already distinguishes `false` (rejected) from
  `null` (unreachable) and keeps the session on `null`
  (`lib/providers/auth_provider.dart:33-55`).
- `AuthService.logout()` calls `_storage.deleteAll()` (`auth_service.dart:482`),
  which is broader than needed and can erase future secure data.
- LNbits 1.7.1 rotates `auth_secret_key`; every old JWT becomes invalid.
- Password reset also invalidates tokens (`#4248`).

**Rules**: Introduce a typed end reason (`tokenRevoked`, `accountDisabled`,
`passwordChanged`, `serverUpgrade`, `userLogout`) and show the matching
localized explanation. `logout()` deletes only session keys; a separate
explicit action clears all data.

## Decision 5 — Wallet-key rotation recovery

**Decision**: On a 404 from a key-authenticated wallet endpoint, treat it as a
*stale-key candidate*, refresh wallets via the JWT once, retry the original
operation once, and never delete local credentials. If refresh does not fix it,
explain and offer re-login.

**Evidence**:

- `admin_api.py:66-76` exposes `POST /admin/api/v1/wallets/reset-keys`
  (superuser), which rotates `adminkey` and `inkey`.
- `decorators.py:136-137,173-174`: a removed key yields `404 "Wallet not found."`
  rather than 401.
- `WalletProvider.initializeWallets` returns early when initialized and sets
  `_isInitialized = true` in `catch` (`wallet_provider.dart:72,98-105`).
- `GET /api/v1/wallets` (`api.py:71-79`) returns the account's wallets using the
  JWT and is the recovery source.

**Rules**: At most one refresh + one retry per operation. Preserve the preferred
wallet by id if it still exists. A plain 404 on a non-key resource stays a
not-found error.

## Decision 6 — Central error taxonomy

**Decision**: Add `lib/core/api/api_error.dart` with an `ApiErrorKind` enum and
a single `ApiError.fromDio(...)`, plus one shared `apiCall<T>()` helper.

**Evidence**:

- `_handleDioError` is duplicated in `auth_service.dart` and
  `wallet_service.dart`; `invoice_service.dart` and `ln_address_service.dart`
  handle errors inline.
- LNbits consistently returns `{"detail": "..."}`; the current code discards it
  and hardcodes English strings.
- `lib/services/payment_error.dart` already proves the value of typed
  classification for payments; auth/wallet errors lack the equivalent.

**Kinds**: `unauthenticated`, `forbidden`, `registrationDisabled`,
`accountDisabled`, `walletKeyStale`, `rateLimited`, `validation`, `serverError`,
`network`, `unknown`.

**Rules**: Keep `PaymentError` for payment semantics; `ApiError` covers
transport/auth/account errors. UI maps `ApiErrorKind` to localized strings.

## Decision 7 — Server version diagnostics

**Decision**: Fetch `GET /api/v1/status` once after a successful login/session
restore, store the version per server, and never block startup.

**Evidence**:

- `api.py:46-60`: authenticated endpoint; returns `version` (plus admin-only
  funding data).
- The client has no version lookup today.

**Use**: Diagnostics/About screen; choose the revocation message; support
reports. Absence or failure is non-fatal.

## Decision 8 — Security items

- Passwords: `UserCredentialsService` base64-encodes `password||hash` in
  `SharedPreferences`; that is reversible, not encryption. Remove reversible
  `SharedPreferences` password storage and `master_encryption_key`, while
  keeping the 5-day local session expiry in `AuthService` and opt-in
  "Remember password" backed exclusively by `FlutterSecureStorage` (Keystore /
  Keychain) plus native OS `AutofillGroup` hints. At startup/session restore,
  migrate non-secret identities (`username`, `serverUrl`) to `saved_accounts_v2`,
  migrate valid legacy opt-in passwords (`remember_password == 1`) into
  `FlutterSecureStorage`, and permanently delete `saved_users_list` and
  `master_encryption_key` without touching session tokens or wallet keys.
- Logging: the `LogInterceptor` in `wallet_service.dart` already disables bodies
  and headers, so it is not the leak. The real problems are
  `invoice_service.dart`, which logs headers (including `X-API-KEY`) on Android
  and prints them around line 348, and `ln_address_service.dart:34-40`, which
  does not set `requestHeader`, so Dio defaults it to `true`. Both only happen
  in debug, but #130 should redact them anyway.
- Least privilege: use `inkey` for reads where LNbits accepts the invoice key
  (`GET /api/v1/wallet` uses `require_invoice_key`; balance/history paths must
  be verified). Keep `adminkey` for writes that require it, with a safe
  fallback only when the invoice key is rejected by an endpoint that genuinely
  needs admin.

## Decision 9 — Invoice history is local

`#111`/`#107` use local filtering to hide cleared invoices. LNbits 1.7.1 has no
payment `DELETE` endpoint and no cancellation API for a pending invoice. The UI
must say "hide from history", never "cancel on server". This is separate from
the auth hotfix.

## Open questions resolved

1. **Cookie challenge**: manual parsing, no new dependency.
2. **Enrollment**: included in #122 (spec FR-003); `verify` and `setup/confirm`
   share the same screen flow.
3. **Saved passwords**: remove reversible `SharedPreferences` storage in #129;
   keep opt-in "Remember password" exclusively in `FlutterSecureStorage`
   (Keystore/Keychain) and migrate valid opt-in entries at startup before
   deleting the legacy payload.

## References

- `lnbits/core/views/auth_api.py`, `two_factor_api.py`, `api.py`,
  `wallet_api.py`, `admin_api.py`, `decorators.py` (v1.7.1).
- LNbits v1.7.0/v1.7.1 release notes and November 8 incident report.
- LaChispa `lib/services/auth_service.dart`, `lib/providers/auth_provider.dart`,
  `lib/providers/wallet_provider.dart`, `lib/services/wallet_service.dart`,
  `lib/services/user_credentials_service.dart`.

# Review Follow-ups: LNbits 1.7.x Compatibility

This file records review feedback that is **not applied in the current pass**,
so nothing is lost while the stacked chain is merged in order. The canonical
delivery order remains in [spec.md](./spec.md#delivery-order-and-issue-triage).

## Applied on their PR branches

The items below are applied on their respective PR branches (`#136`–`#139`), not
on this documentation branch (`#134`). The corresponding checkboxes in
`tasks.md` stay unchecked until each PR merges into `main`.

### #136 / #130 — credential log redaction (`7146fb6`)

Verified by CI: 13/13 redaction tests, `arm64-v8a` debug APK and
`test-fix-130-redact-api-logs-bbf7a00` prerelease. Verified on device
(`arm64-v8a`, non-2FA account): login, send, receive and decode; the leak grep
is empty and a debug build of the same commit shows `<redacted>` for
`X-API-KEY`, `payment_secret` and `preimage`.

- Removed the password-verifier and length prints in
  `user_credentials_service.dart`.
- `ln_address_service.dart`: disabled header logging, removed key-prefix and
  header dumps, and redacts error bodies.
- `invoice_service.dart`: voucher errors log the original response object so
  `redactForLog` can mask sensitive keys.
- `redactText` now covers the complete `Authorization`/`Cookie` values,
  quoted `authorization` fields, escaped quotes, unquoted `key: value` and Dart
  `Map.toString()` text; `preimage` is treated as sensitive.
- Removed the saved-user prints in the login screen and the currency-rate header
  print.
- Added regression tests for each redaction case.
- CodeRabbit follow-up (`7146fb6`): split the assignment pattern into
  map-style (colon, ends at a comma) and query-style (equals, ends at `&` or
  whitespace), so a query password containing a comma and every cookie value
  are fully redacted.

### #137 / #127 — API error taxonomy (`23b9ec8`)

Verified by CI (analyze + 28 tests) and on device with
`test-fix-127-api-error-mapping-ec5e9eb`: login, closed registration, invalid
invoice, send/receive and Lightning Address against `lachispa.me`; a server
without LNURLP now shows the actionable message without the `Exception:`
prefix.

- A 404 is `walletKeyStale` only when the detail contains `wallet not found`
  (case-insensitive); every other 404 stays `unknown`. The `createLNAddress`
  comment now states that LNbits uses the same message for a rotated key.
- `ln_address_provider.dart` decides the LNURLP notice with
  `statusCode == 404` instead of `kind == unknown`.
- `extractDetail` discards HTML bodies and caps details at 300 characters.
- `10send_screen.dart` renders `ApiError` with `localizedMessageWithDetail`.
- Invoice creation/decoding retry the next endpoint on
  `400/404/405/422/520` and transport errors; `401/403/429` and other 5xx are
  terminal; `lastException` is set before `continue`.
- `deleteWallet` uses `/api/v1/wallet` with `keyAuthenticated: true`.
- `isAuthRejection` no longer includes `forbidden`.
- `createLNAddress` keeps the server detail (for example "username taken").
- `_cleanExceptionText` strips Dart's `Exception: ` prefix from Lightning
  Address errors.
- Regenerated `lib/l10n/generated/*` and added regression tests.
- CodeRabbit follow-up (`0e9b90d`): redact a detail before truncating it,
  redact Lightning Address details before storing/printing them, clear the
  stale `ApiError` when an exception replaces the message, localize
  `ApiError`/`PaymentError` in the bolt11 decode catch and classify `ApiError`
  in the voucher analyzer.

### #138 / #123 — single login endpoint (`0e27be4`)

Verified by CI and with `test-fix-123-login-single-endpoint-0e27be4`.

- Login requires `statusCode == 200` before `_processLoginResponse`; a `3xx`
  cannot create a session.
- Removed the synthetic `session_<timestamp>` token. A `200` without an
  `access_token` fails explicitly; a 2FA challenge reports that 2FA is required
  until #140 adds the real flow.
- `_baseUrlOf` accepts only `http://`/`https://` and strips every trailing
  slash.
- `AuthService` accepts an injectable `ApiClient`; tests cover single-request
  login, `3xx`, tokenless `200`, 2FA challenge, `401` and `429`.

### #139 / #126 — session invalidation (`b38c7e2`)

Verified by CI and with `test-fix-126-session-invalidation-b38c7e2`.

- The `default:` branch of `validateSession` returns
  `SessionValidation.unreachable()`; only `401/403/422` reject.
- `AuthChecker` sends the user to `LoginScreen` when `sessionEndReason != null`.
- A non-200 validation response (including 3xx) is unreachable.
- Neutral 401 wording in all seven locales.
- Dropped the #120 claim, corrected the storage note, cleared `_apiError` on
  rejection, regenerated l10n and added `validateSession` tests.

## Deferred until the lower PRs merge

These items are valid, but they belong to a branch that is stacked above the
one currently under review. Applying them now would force repeated rebases.
They are applied bottom-up, one PR at a time.

### #140 / #122 — 2FA

- Allow recovery codes at login (free-text toggle, up to 64 characters); keep
  six digits for enrollment confirmation.
- Distinguish an invalid code from an expired/invalidated challenge and return
  to login for the latter.
- Clear `_twoFactorSetup` and `_twoFactorEnrollmentRequired` on success.
- Add `PopScope`, await/cancel the signup challenge, and disable submission
  until enrollment setup succeeds with localized errors.
- Verify `statusCode == 200`, surface `acknowledgeRecoveryCodes` failures, put
  `access_token` before key fields, use theme tokens, regenerate l10n.

### #141 / #125 — wallet-key rotation

- Add a session-generation guard so a reload that finishes after `reset()`
  cannot restore the previous account's wallets or keys.
- Preserve the currently selected wallet by id during recovery, not only the
  persisted preference.
- The 2FA/invoice/session findings that CodeRabbit repeats on this PR are fixed
  in #140/#139/#137 and disappear after rebasing.

### #131 / invoice-key reads — test fixture (`46f9f37`)

Not review feedback: the rotation tests returned already-rotated keys on the
first wallet load, so the invoice-key read assertions failed in CI. Fixed on the
branch; the #131 PR opens only after the chain merges.

## Deliberately not implemented now

- **A specific message for a 404 on `/api/v1/auth`.** Today it falls back to the
  generic message plus the server detail. A "wrong URL or not an LNbits server?"
  message needs a new `ApiErrorKind` and its seven translations; kept out of
  #138.
- **Localization of pre-existing Lightning Address messages.** The provider and
  service still build English strings (extension unavailable, no connectivity,
  wallet not found, etc.). Moving them to the seven locales needs typed errors
  (`LNAddressException` kinds) and placeholder messages, which is a separate
  refactor; #137 only stops leaking the raw `Exception:` prefix.
- **Web 2FA challenge cookie.** Browser-managed `HttpOnly` challenge cookies
  with `withCredentials` require the LNbits server to enable credentialed CORS
  (`Access-Control-Allow-Credentials: true` with an explicit origin), which the
  client does not control. The app targets Android first; revisit only if Web
  2FA becomes in scope.
- **Cosmetic/theme refactors** in `TwoFactorScreen`. Kept out of the security and
  correctness fixes to keep the diffs reviewable.

## Process

1. Fix and merge #136.
2. Rebase #137 on `main`, apply its items, validate, and merge.
3. Repeat for #138, #139, #140 and #141 in that order.
4. Do not open a PR for #131 until the chain is merged.

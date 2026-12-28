# LNbits API Contract (verified against 1.7.1)

Base URL is user-selected (default `https://lachispa.me`). All paths below are
relative to it. JSON unless noted.

## Authentication

### `POST /api/v1/auth`

Login with username and password.

Request:

```json
{ "username": "alice", "password": "secret" }
```

Success (no 2FA):

```json
{ "access_token": "<jwt>", "token_type": "bearer" }
```

Also sets `cookie_access_token` and `is_lnbits_user_authorized` (httponly), but
the client uses `access_token`.

Success (2FA required):

```json
{ "two_factor_required": true, "enrollment_required": false }
```

- HTTP 200, no `access_token`.
- Sets `two_factor_challenge=<jwt>` (httponly, max-age 300).
- `enrollment_required: true` means the account has not enrolled TOTP yet.

Errors:

| Status | `detail` (examples) | Client classification |
|---|---|---|
| 401 | invalid credentials | `unauthenticated` |
| 403 | account/method disabled | `forbidden` / `accountDisabled` |
| 429 | too many attempts | `rateLimited` |
| 422 | validation | `validation` |
| 5xx | server/proxy error | `serverError` |
| timeout / no connection | — | `network` |

**Client rule**: never synthesize a token when `access_token` is absent.

### `POST /api/v1/auth/register`

Request:

```json
{ "username": "alice", "password": "secret", "password_repeat": "secret" }
```

Success: same shape as login (`_login_response`), including the 2FA challenge
case.

Errors:

- `403 "Account creation is disabled."` — public registration off (1.7 default).
  **Stop the fallback chain immediately.**
- `403 "Register by 'Username and Password' not allowed."` — auth method off.
- `400` — passwords do not match, invalid/missing username, existing username,
  invalid email.
- `404/405` — route absent on older/limited servers; only then may a legacy
  fallback be attempted.

### 2FA (prefix `/api/v1/auth/2fa`)

Identity for every call: `Authorization: Bearer <two_factor_challenge>` during
login, or a real access token for status/disable operations.

| Method | Path | Body | Success |
|---|---|---|---|
| GET | `/status` | — | `{available, mandatory, enrolled, challenge, recovery_remaining, recovery_saved, verification_required}` |
| POST | `/setup` | — | `{secret, uri}` |
| POST | `/confirm` | `{code}` | `{access_token, token_type, recovery_codes}` |
| POST | `/verify` | `{code}` | `{access_token, token_type}` |
| POST | `/recovery` | — | `{recovery_codes}` |
| POST | `/recovery/acknowledge` | — | `{status: "success"}` |
| DELETE | `/api/v1/auth/2fa` | — | `{access_token, token_type}` |

Verified `v1.7.1` rules for authenticated 2FA management:
- `GET /status` returns `404` on LNbits 1.6.x. `verification_required: true`
  indicates the current session token exceeds LNbits's recent-auth threshold
  (`auth_credetials_update_threshold`, 120 s by default).
- `POST /setup`, `POST /confirm`, `POST /recovery`, `POST /recovery/acknowledge`,
  and `DELETE /api/v1/auth/2fa` require recent authentication; when stale they
  return `401` with `token-expired: true` and/or
  `"Please log in again before changing account security."` (or
  `"Fresh two factor verification required."` when 2FA is already enrolled).
- `POST /setup` returns `409 "An authenticator is already enrolled."` if TOTP is
  already configured.
- Both `POST /confirm` and `DELETE /api/v1/auth/2fa` rotate `config.revision`
  (invalidating the previous JWT) and return a fresh `access_token` that the
  client must persist immediately.

Errors: `401` expired/invalid challenge, stale recent-auth, or invalid code;
`403` 2FA disabled or mandatory (on `DELETE`); `409` already enrolled (on
`/setup`); `429` too many attempts; `400` validation. On `401`, distinguish the
cause from the response headers and `detail`:
- stale recent-auth (`token-expired: true` or `"before changing account
  security"` / `"Fresh two factor verification required."`) — reauthenticate
  interactively to obtain a fresh token without clearing the session;
- invalid or already-used code (`"Invalid or already used code."`) — keep the
  active challenge/setup, show a localized error, and allow retry;
- expired or invalidated challenge (`"Verification expired. Please log in
  again."`, `"Account security changed. Please log in again."`) — discard the
  challenge and return the user to login.

### `GET /api/v1/status`

Requires an authenticated account (`access_token`).

```json
{ "server_time": 1763000000, "up_time": 1234, "up_time_seconds": 1234, "version": "1.7.1" }
```

Admin accounts receive extra funding-source fields. The client uses only
`version`. Best-effort, short timeout, non-blocking.

## Wallets

### `GET /api/v1/wallets`

Requires an account token/JWT. A `?usr=<user ID>` credential is accepted only
when user-ID authentication is enabled in LNbits; it rejects admin accounts and
the 2FA flow still applies. Returns the account's wallets:

```json
[ { "id": "...", "name": "...", "adminkey": "...", "inkey": "...", "balance_msat": 0 } ]
```

Used for initial load and for key-rotation recovery. Keys may be omitted when the
token lacks write access.

### Key-authenticated wallet endpoints

Examples: `GET /api/v1/wallet`, balance and payment-history calls with
`X-Api-Key: <adminkey|inkey>`.

- `GET /api/v1/wallet` accepts the **invoice key** (`require_invoice_key`).
- A rotated/removed key returns **`404 "Wallet not found."`** — not 401.
- `401` means missing/invalid credential; `403` means the key type/account is not
  allowed for the operation.

**Client rule**: 404 on these endpoints is a `walletKeyStale` *candidate*. Try
one refresh through `GET /api/v1/wallets` and one retry; otherwise surface a
recoverable error.

## Admin (operator-side, not called by the app)

### `POST /admin/api/v1/wallets/reset-keys`

Superuser only. Rotates every wallet's `adminkey` and `inkey`. This is the event
that triggers stale-key recovery; the client never calls it.

## Payments (unchanged)

- `POST /api/v1/payments` accepts `bolt11` (normalized to `payment_request`) and
  persists `extra`.
- Amountless BOLT11 invoices are rejected by `POST /api/v1/payments` with
  `Amountless invoices not supported.` in both LNbits `1.6.x` and `1.7.1`.
  `CreateInvoice.amount` is only forwarded to `pay_offer` for BOLT12 offers;
  `pay_invoice` receives no amount for BOLT11. The client therefore rejects an
  amountless BOLT11 locally after decoding (`amount == BigInt.zero`) with
  `amountless_invoice_error` and does not enter the amount/confirmation flow.
  Positive sub-satoshi invoices are not treated as amountless.
- `GET /api/v1/payments/{payment_hash}` (`api_payment`, same response shape in
  `v1.6.2` and `v1.7.1`) accepts either wallet key in `X-API-KEY`; the client sends the
  invoice key. For the owning wallet it answers:
  - paid: `{"paid": true, "preimage": ..., "details": Payment}` (no top-level
    `status`);
  - failed: `{"paid": false, "status": "failed", "details": Payment}`;
  - pending: `{"paid": false, "status": "pending", "preimage": null,
    "details": Payment}`, or `{"paid": false, "details": Payment}` when the
    funding-source check raised.

  `details.fee` is in millisatoshis and negative for outgoing payments. While a
  payment is pending it holds the fee reserve (`-abs(fee_reserve_total_msat)`),
  not the final fee, so the client does not show it until the payment
  succeeds. The body contains the preimage and is never logged. The payment
  result screen polls this endpoint to turn a pending result into a completed
  or failed one.
- There is **no** documented `DELETE` for payments in 1.7.1. Clearing an invoice
  from the history screen is a local presentation concern.
- `PATCH /api/v1/payments/{hash}/extra` requires a successful payment and wallet
  share permissions; not used by this feature.

### Payment metadata and Lightning Address (#117)

Read from the LNbits source at tags `v1.2.1`, `v1.3.1`, `v1.4.2`, `v1.5.6`,
`v1.6.2` and `v1.7.1`. Not exercised against a running server.

- `POST /api/v1/payments` with `out: true` passes the request `extra` to
  `pay_invoice` (`v1.3.1`, `v1.6.2`, `v1.7.1`). `calculate_fiat_amounts` starts
  from that dict and only adds `wallet_fiat_currency`, `wallet_fiat_amount`,
  `wallet_fiat_rate` and `wallet_btc_rate`, so client keys are kept. The client
  sends `comment` and, when the amount was entered in fiat, `fiat_currency`,
  `fiat_amount`, `fiat_rate` and `btc_rate`: the names LNbits itself writes for
  an invoice created in a fiat unit.
- `memo` on an outgoing payment is forwarded as the payment description only in
  `v1.7.1`; `v1.3.1` and `v1.6.2` do not read it. Data that must survive on
  every supported version goes in `extra`.
- `POST /api/v1/payments` with `out: false` and `unit: "sat"` also keeps the
  request `extra` (`v1.3.1`, `v1.6.2`, `v1.7.1`). LNbits writes `fiat_*` itself
  only when `unit` is a fiat currency different from the wallet's.
- `POST /api/v1/payments/lnurl` changed its body:
  - up to `v1.2.1` (`CreateLnurl`): `description_hash`, `callback`, `amount`
    (msat), `comment`, `description`, `unit`. `description` becomes the payer's
    memo. There is no `extra` field.
  - from `v1.3.1` to `v1.7.1` (`CreateLnurlPayment`): `res` or `lnurl`, `amount`
    (msat), `comment`, `unit`, `internal_memo`. Without `res` and `lnurl` the
    handler answers 400 `Missing LNURL or LnurlPayResponse data.` as its first
    check, before the payee is contacted. There is no `extra` field, and a fiat
    `unit` makes LNbits convert the amount at its own rate.

**Client rule**: `sendPaymentToLightningAddress` sends the legacy body. When the
answer carries `Missing LNURL or LnurlPayResponse data`, nothing was paid, and
the client completes the LNURL-pay flow itself once: it requests the invoice
from the payee's callback, decodes it with `POST /api/v1/payments/decode` using
the invoice key, refuses it unless `amount_msat` equals the confirmed amount
(LUD-06), and pays it through `POST /api/v1/payments` with `extra`. Any other
error of the native endpoint is not retried. On servers that accept the legacy
body (`v1.2.1` and earlier) the fiat metadata is not stored.

## Version compatibility

| LNbits | Login | 2FA | Register closed | Wallet reset | BOLT11 |
|---|---|---|---|---|---|
| 1.6.x | `/api/v1/auth` works | not present | operator choice | possible | works |
| 1.7.0 | `/api/v1/auth` works | challenge enforced when enabled | default off | possible | works |
| 1.7.1 | same | same | same | same | works; JWT secret rotated if auto-generated |

The client must remain compatible with 1.6.x: it only enters the 2FA flow when
the server asks for it, and it does not require `/api/v1/status` to be present.

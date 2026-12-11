# Feature Specification: LNbits 1.7.x Compatibility

**Created**: 2026-12-07

**Status**: Ready for implementation

**Input**: User request: “revisa a cuales les podemos dar solucion de mas simple a complejo pero la prioridad es que la apk resuelva los problemas que se generaron por actualizacion de lnbits que es el backend. necesito un agent.md y spec del proyecto para las implementaciones.”

## User Scenarios & Testing

### User Story 1 - Sign in to updated LNbits (Priority: P1)

As a LaChispa user, I can sign in to an LNbits 1.7.x server and reach my wallet
only after the server has issued a valid token or I have completed its 2FA
challenge.

**Why this priority**: The current client treats some HTTP 200 responses without
a token as successful and can store a synthetic session token. With 2FA enabled
this leaves the user in the app without an authenticated wallet.

**Independent Test**: Exercise login against successful token, invalid
credentials, 2FA-required, and malformed-success responses. Verify the app
reaches the wallet only with a real token.

**Acceptance Scenarios**:

1. **Given** a valid username and password on a server without 2FA, **When** the
   user signs in, **Then** the app stores the real token returned by LNbits.
2. **Given** a server responds with `two_factor_required`, **When** the user
   signs in, **Then** the app requests the required code/enrollment and does not
   create or persist a session until LNbits returns a real token.
3. **Given** a bad code or expired challenge, **When** verification fails,
   **Then** the user receives a clear localized error and can retry or return to
   login without a false authenticated state.
4. **Given** an ordinary login response has no token and no 2FA challenge,
   **When** the response is processed, **Then** authentication fails explicitly.
5. **Given** signup completes but requires a second factor or returns no real
   token, **When** the response is processed, **Then** the app does not persist
   a synthetic token or treat signup as an authenticated session.

### User Story 2 - Understand login and registration failures (Priority: P1)

As a user, I receive an actionable explanation when credentials are rejected,
public registration is disabled, attempts are rate-limited, or the backend is
temporarily unavailable.

**Why this priority**: LNbits 1.7.x closes public registration by default and
the current fallback chains can hide the actual 403 behind a later 404.

**Independent Test**: Return 401, 403 with registration-disabled detail, 404,
429, 5xx, and network timeout from a test server; check distinct localized
outcomes.

**Acceptance Scenarios**:

1. **Given** a correctable authentication failure, **When** login is attempted,
   **Then** the app reports invalid credentials without masking the status.
2. **Given** public registration is disabled, **When** signup is attempted,
   **Then** the app explains that the operator must enable/invite the account
   and does not continue probing endpoints after an explicit 403.
3. **Given** a 429, server error, or network timeout, **When** login is
   attempted, **Then** the app reports the appropriate retry/connectivity
   guidance rather than invalid credentials.

### User Story 3 - Recover from session revocation and wallet-key rotation (Priority: P1)

As a returning user, I can recover after LNbits rotates its JWT signing secret
or the operator resets wallet keys without losing local wallet preferences or
being logged out because of a temporary outage.

**Why this priority**: LNbits 1.7.1 invalidates existing JWTs, and wallet-key
rotation can leave cached credentials stale.

**Independent Test**: Simulate revoked JWT, transient 5xx/timeout, stale wallet
key, and successful wallet-list refresh. Verify the state and retry behavior.

**Acceptance Scenarios**:

1. **Given** the server explicitly rejects a previously valid session,
   **When** validation completes, **Then** the app asks the user to sign in
   again with an explanatory message and preserves wallet credentials.
2. **Given** session validation times out or returns 5xx, **When** the app
   starts, **Then** it keeps the session and offers/retries validation instead
   of forcing logout.
3. **Given** a wallet key is stale, **When** a protected wallet operation
   fails, **Then** the app refreshes wallets through the authenticated account
   once, retries the original operation at most once, and preserves local data.
4. **Given** key refresh does not resolve the failure, **When** the retry ends,
   **Then** the app explains the next step and does not loop or erase
   credentials.

### User Story 4 - Diagnose server compatibility (Priority: P2)

As a user or support person, I can see the LNbits server version when available,
without the version check blocking login or app startup.

**Why this priority**: Version information helps distinguish server behavior
and diagnose support reports, but is not required for basic payments.

**Independent Test**: Return a version from `/api/v1/status`, then test a failed
or unsupported status request; app startup must succeed in both cases.

**Acceptance Scenarios**:

1. **Given** the authenticated server returns its version, **When** server
   information is shown, **Then** the version is available in diagnostics.
2. **Given** the version endpoint is unavailable, **When** the app starts,
   **Then** login and wallet use continue normally.

### Edge Cases

- A 200 response contains `two_factor_required` but no access token.
- `enrollment_required` is true; the challenge expires during setup or
  confirmation.
- Registration returns an explicit 403, while older supported servers may
  return 404/405 for a route.
- A server returns non-JSON, missing, or unexpected `detail` fields.
- Session validation fails due to a network error, 5xx, revoked JWT, or disabled
  account; these outcomes must not be conflated.
- A wallet-key 404 may mean a stale key or a missing resource. Classify it using
  the endpoint and response contract; do not infer rotation from every 404.
- Wallet refresh succeeds but the preferred wallet no longer exists.
- A recovery refresh or retry fails; no unbounded retry is allowed.
- Server-version discovery is unsupported or unauthenticated on an older
  instance.

## Requirements

### Functional Requirements

- **FR-001**: Login MUST use the verified LNbits authentication contract; the
  supported `/api/v1/auth` path is the expected path for LNbits 1.6.x and 1.7.x.
- **FR-002**: The app MUST NOT create, accept, or persist a synthetic session
  token or report authentication success without a real token or explicit
  pending-2FA state.
- **FR-003**: The app MUST support the 2FA verification and enrollment states
  required by LNbits, including clear handling of invalid and expired
  challenges. Challenge credentials MUST remain ephemeral.
- **FR-004**: Signup MUST stop on an explicit registration-disabled response and
  show an actionable localized message.
- **FR-005**: API failures MUST be represented consistently enough to
  distinguish authentication rejection, registration disabled, rate limiting,
  validation, stale-key candidates, server errors, and network errors.
- **FR-006**: Session validation MUST preserve a session on transient network
  and server failures, and MUST explain an explicit server-side revocation.
- **FR-007**: Wallet recovery MUST refresh account wallets and retry a
  recoverable operation no more than once, without deleting local credentials
  or user data.
- **FR-008**: Server-version lookup MUST be non-blocking and best-effort.
- **FR-009**: No logs or diagnostics MUST expose passwords, API keys, JWTs,
  cookies, or sensitive request/response bodies.
- **FR-010**: New user-facing messages MUST be translated in all seven current
  locales.
- **FR-011**: The client MUST preserve existing BOLT11 payment behavior; this
  compatibility work does not change LNbits server configuration.

### Key Entities

- **Authenticated session**: A server-issued access token and the account/server
  identity associated with it; it is not established by an HTTP status alone.
- **2FA challenge**: A short-lived, in-memory credential that permits only the
  LNbits verification/enrollment flow and is replaced by a real access token on
  completion.
- **Wallet credentials**: The current wallet keys and wallet identifier
  refreshed from LNbits; key changes must not erase unrelated local state.
- **API error**: A normalized failure category derived from HTTP status,
  endpoint context, and the server response, suitable for localized UI.

## Success Criteria

### Measurable Outcomes

- **SC-001**: No successful login or signup stores a token with a `session_` or
  `new_user_` prefix; automated tests cover both response shapes.
- **SC-002**: A successful standard login uses one supported authentication
  request and no connectivity preflight or dead-endpoint probes.
- **SC-003**: Automated tests verify distinct user outcomes for 401, 403, 429,
  5xx, timeout, 2FA-required, and malformed-success responses.
- **SC-004**: A transient session-validation failure never clears the stored
  session; an explicit rejection provides a localized re-login explanation.
- **SC-005**: Wallet recovery performs at most one refresh and one retry, and
  leaves saved wallet preferences and user data intact.
- **SC-006**: The login, registration, and recovery messages are present in all
  seven supported locales.
- **SC-007**: Existing BOLT11 send/receive regression tests pass on the Android
  build and shared Flutter code remains analyzable.

## Assumptions

- LNbits 1.6.x and 1.7.x both support `POST /api/v1/auth` with the request body
  currently expected by LaChispa; verify against a supported test instance
  before implementation.
- A 2FA challenge is short-lived and must never be treated as an access token.
- Public registration being disabled is expected server policy; the APK should
  explain it, not change server settings.
- The primary release target is Android, but these changes are in shared Flutter
  code and should preserve other supported platforms.
- New and changed API error messages should be based on verified LNbits
  response contracts, not hardcoded assumptions about every 403 or 404.

## Delivery Order and Issue Triage

This section is the single source of truth for the delivery order. Other
documents point here instead of repeating it. Review feedback that is deferred to
a higher branch is tracked in
[`review-followups.md`](./review-followups.md).

1. **#130** — redact sensitive logs (release gate).
2. **#127** — central API error taxonomy. It also delivers **#124**
   (registration-disabled handling), which is absorbed into this issue.
3. **#123** — single login endpoint.
4. **#126** — session revocation vs transient failures. **#128**
   (server-version diagnostics) may ship with it.
5. **#122** — real 2FA verify/enrollment flow.
6. **#125** — wallet-key rotation recovery.
7. **#131** — invoice key for read-only operations (after #125).

**#128** is independent and may ship at any point. **#129** is a separate
security migration. **#132** (remove the Boltz screen) is resolved and was
delivered in #135.

The effort estimates below are relative (S/M/L), not time commitments. P0 items
are release blockers for the affected behavior; security logging is a release
gate even though the code change is small. Start the #122 2FA contract/design
early, but do not ship it until the login and error-state foundations are in
place.

#### S — Quick, isolated fixes

| Issue | Priority / dependency | Recommendation |
|---|---|---|
| [#123](https://github.com/lachispame/lachispa/issues/123) | P0; after #127 (then trivial) | Remove dead login probes and preflight; use supported auth endpoint. |
| [#130](https://github.com/lachispame/lachispa/issues/130) | P0 release gate; independent | Stop logging sensitive headers/bodies and remove key-bearing prints. |

#### S-M — Small behavior / diagnostics

| Issue | Priority / dependency | Recommendation |
|---|---|---|
| [#124](https://github.com/lachispame/lachispa/issues/124) | P0; use #127 error type | Stop signup fallback on explicit 403; localize the closed-registration explanation. |
| [#128](https://github.com/lachispame/lachispa/issues/128) | P1; independent | Add best-effort server-version diagnostics; do not block startup. |

#### M — Shared foundation and recovery

| Issue | Priority / dependency | Recommendation |
|---|---|---|
| [#127](https://github.com/lachispame/lachispa/issues/127) | P0 foundation for #124-126 | Normalize API failures once; preserve endpoint context for 404 classification. |
| [#126](https://github.com/lachispame/lachispa/issues/126) | P0; uses #127 | Explain revoked JWT; keep session on transient failures and preserve wallet keys. |
| [#125](https://github.com/lachispame/lachispa/issues/125) | P0; uses #127 | Reload wallet keys and retry once after verified stale-key failure. |
| [#131](https://github.com/lachispame/lachispa/issues/131) | P1 security hardening | Use invoice key for read-only operations after confirming endpoint support and safe fallback behavior. |

#### L — Core auth and security migration

| Issue | Priority / dependency | Recommendation |
|---|---|---|
| [#122](https://github.com/lachispame/lachispa/issues/122) | P0; follows #123 and shared auth/error model | Implement real 2FA verify/enrollment flow; never ship a synthetic-token path. |
| [#129](https://github.com/lachispame/lachispa/issues/129) | P1 security; separate migration | Replace reversible saved-password storage with session persistence; plan and test migration before deleting legacy data. |

The P0 marker on #122 is about release priority, not an instruction to postpone
its design. The technical plan, verified backend contracts and ordered tasks
live in [plan.md](./plan.md), [research.md](./research.md),
[contracts/lnbits-api.md](./contracts/lnbits-api.md) and
[tasks.md](./tasks.md); they follow the order above.

**Operator safety note**: Do not enable mandatory 2FA or reset wallet keys for
users of the current APK until the corresponding #122/#125 recovery behavior is
implemented and released. This is a rollout precaution, not a request for the
app to modify server settings.

Issue [#121](https://github.com/lachispame/lachispa/issues/121) is the
umbrella analysis, not a separate implementation. The LNbits authentication
and wallet behavior above is based on that report and the current client code;
verify backend details during implementation.

### Remaining Open Issues (outside the LNbits hotfix)

| Issue | Effort | Recommendation |
|---|:---:|---|
| [#132](https://github.com/lachispame/lachispa/issues/132) Remove Boltz screen | S | **Resolved in #135.** |
| [#120](https://github.com/lachispame/lachispa/issues/120) Startup failure with VPN | M-L | Investigate separately; report points to network/VPN conditions, not yet a confirmed LNbits 1.7 regression. |
| [#117](https://github.com/lachispame/lachispa/issues/117) Fiat then/now history | M | Covered by open PR #119; review before starting duplicate work. |
| [#113](https://github.com/lachispame/lachispa/issues/113) Paste QR from gallery | M | Covered by open PR #114. |
| [#112](https://github.com/lachispame/lachispa/issues/112), [#107](https://github.com/lachispame/lachispa/issues/107) Clear pending invoices/history | M | Covered by open PR #111; verify UI means “hide from history,” not server-side invoice cancellation. |
| [#74](https://github.com/lachispame/lachispa/issues/74) FixedFloat WebView on Android 10 | M | Separate platform compatibility investigation. |
| [#68](https://github.com/lachispame/lachispa/issues/68) Invoice Key QR for POS | M | Covered by open PR #99; verify it displays the actual invoice key, not the admin key. |
| [#67](https://github.com/lachispame/lachispa/issues/67) Async mounted guard | S | Covered by open PR #115. |
| [#66](https://github.com/lachispame/lachispa/issues/66) Locale decimal validation | S-M | Good isolated bug fix after P0 backend compatibility. |
| [#63](https://github.com/lachispame/lachispa/issues/63), [#62](https://github.com/lachispame/lachispa/issues/62) Release workflow/docs | S | Small independent CI/documentation fixes; validate workflow behavior before merging. |
| [#49](https://github.com/lachispame/lachispa/issues/49), [#46](https://github.com/lachispame/lachispa/issues/46) Amountless invoices | M-L | Related payment-flow work; define the supported receive/pay semantics before implementation. |
| [#47](https://github.com/lachispame/lachispa/issues/47) Insufficient-funds message | S | Small UX improvement. |
| [#45](https://github.com/lachispame/lachispa/issues/45) Lightning Address note not saved | M | Separate payment metadata investigation. |
| [#30](https://github.com/lachispame/lachispa/issues/30) iOS app | L | Broad platform/release scope; split into concrete deliverables before work. |

### Open Pull Requests

GitHub reported the following as open at triage time. `MERGEABLE` indicates no
reported merge conflict, not approval or passing checks; the API response had
no status checks for these PRs.

| PR | State / effort | Recommendation |
|---|---|---|
| [#119](https://github.com/lachispame/lachispa/pull/119) Fiat then/now | Open, mergeable / M | Review LNbits request payload and scope before merge; not required for the auth hotfix. |
| [#115](https://github.com/lachispame/lachispa/pull/115) Mounted guard | Open, mergeable / S | Low-risk isolated fix; can proceed independently. |
| [#114](https://github.com/lachispame/lachispa/pull/114) QR from gallery | Open, mergeable / M | Independent feature; defer behind P0 compatibility. |
| [#111](https://github.com/lachispame/lachispa/pull/111) Clear pending invoice history | Open, mergeable / M | Review local filtering and copy; remote cancellation is not established by the reported API contract. |
| [#99](https://github.com/lachispame/lachispa/pull/99) Invoice Key QR | Open, mergeable / M | Hold until the model/key source is confirmed as the invoice key and rotation behavior is clear. |
| [#97](https://github.com/lachispame/lachispa/pull/97) HCE receive | Open draft, mergeable / L | Keep draft; separate NFC/API/security review. Not a blocker for LNbits auth recovery. |

## Out of Scope

- Changing LNbits server policy, enabling public registration, resetting server
  keys, or changing server-side 2FA settings.
- Replacing or redesigning BOLT11, Lightning Address, or LNURL payment
  protocols, except for regressions directly demonstrated by the compatibility
  work.
- Treating local invoice-history filtering as remote cancellation.
- Combining the separate password-storage migration (#129) with the urgent
  authentication fix without a reviewed migration plan.


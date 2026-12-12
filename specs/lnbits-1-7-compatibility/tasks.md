# Tasks: LNbits 1.7.x Compatibility

**Input**: Design documents from `/specs/lnbits-1-7-compatibility/`

**Prerequisites**: `spec.md`, `plan.md`, `research.md`, `data-model.md`,
`contracts/lnbits-api.md`, `quickstart.md`

**Review follow-ups**: review feedback deferred to a later branch is tracked in
[`review-followups.md`](./review-followups.md).

**Delivery rule**: every code task ends with a device test of a debug-signed
`arm64-v8a` APK (built by CI or locally). Open the PR to `lachispame/lachispa`
only after the user confirms the release.

**Order**: the canonical delivery order is defined in
[`spec.md`](./spec.md#delivery-order-and-issue-triage); the phases below follow
it. `#130` is the easiest release; `#127` is the leverage point (and absorbs
#124); `#122` is the largest.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel with other `[P]` tasks (different files)
- **[Story]**: `US1` login/2FA, `US2` actionable errors/security, `US3`
  session/wallet recovery, `US4` diagnostics, `OPS` delivery

---

## Phase 1: Setup and delivery channel (OPS)

- [x] T002 [P] Add `AGENTS.md` with the branch → APK → device test → PR loop and
      the repository engineering principles.
- [x] T004 [P] Add `specs/lnbits-1-7-compatibility/spec.md`, `plan.md`,
      `research.md`, `data-model.md`, `quickstart.md`,
      `contracts/lnbits-api.md` and `checklists/requirements.md`.
- [x] T007 Open a docs PR to `lachispame/lachispa` for this branch after review;
      it carries no APK behavior change.

**Checkpoint**: the spec documents and agent rules exist; the feature is ready
for implementation.

---

## Phase 2: Quick security win — redact logs (#130, US2) 🎯 easiest

**Goal**: No API key, JWT, password, cookie or sensitive body reaches logcat.

- [ ] T008 [US2] Add a redaction helper (headers + body) in
      `lib/core/api/api_client.dart` or a small `lib/core/api/redaction.dart`.
- [ ] T009 [US2] Redact the remaining Dio logging: in
      `lib/services/invoice_service.dart` disable header logging on Android and
      remove the header print (~line 348); in `lib/services/ln_address_service.dart`
      (~lines 34-40) set `requestHeader = false` so Dio does not log `X-Api-Key`.
      The `wallet_service.dart` interceptor already disables bodies and headers;
      keep it that way.
- [ ] T010 [P] [US2] Audit and remove secret-bearing prints in
      `lib/services/auth_service.dart`, `lib/services/user_credentials_service.dart`
      and `lib/providers/*.dart`.
- [ ] T011 [P] [US2] Confirm `lib/services/wallet_service.dart` never logs request
      headers or bodies and that no print exposes a key, token or cookie.
- [ ] T012 [US2] Add a focused test asserting redaction of `X-Api-Key`,
      `Authorization`, `cookie_access_token` and `password` in
      `test/core/api/redaction_test.dart`.
- [ ] T013 [US2] **Test release gate**: push branch `fix/130-redact-api-logs`,
      user installs the arm64-v8a debug APK, triggers login/send/receive, confirms
      no secret appears in `adb logcat` (user-side check).

**Checkpoint**: #130 can be PR'd independently.

---

## Phase 3: Error taxonomy foundation (#127, US2)

**Goal**: One normalized error type and one Dio call wrapper used by all
services.

- [ ] T014 [US2] Create `lib/core/api/api_error.dart` with `ApiErrorKind`
      (`unauthenticated`, `forbidden`, `registrationDisabled`,
      `accountDisabled`, `walletKeyStale`, `rateLimited`, `validation`,
      `serverError`, `network`, `unknown`), `ApiError` and
      `ApiError.fromDio(DioException, {String? endpoint})`.
- [ ] T015 [US2] Extract `detail` from string bodies, `{detail}`, and FastAPI
      validation lists; preserve endpoint context for 404 classification.
- [ ] T016 [US2] Create `lib/core/api/api_client.dart` with one Dio
      configuration (timeouts, User-Agent, proxy, redacted logging) and a generic
      `apiCall<T>()` that throws `ApiError`.
- [ ] T017 [US2] Refactor `lib/services/wallet_service.dart` to remove
      `_handleDioError` and use `apiCall`/`ApiError`.
- [ ] T018 [P] [US2] Refactor `lib/services/invoice_service.dart` and
      `lib/services/ln_address_service.dart` similarly. Keep
      `lib/services/payment_error.dart` for payment semantics.
- [ ] T019 [US2] Map `ApiErrorKind` to localized strings in the shared UI layer;
      remove hardcoded English error text from services.
- [ ] T020 [P] [US2] Add `lib/l10n` keys for the error kinds in `app_es.arb`,
      `app_en.arb`, `app_de.arb`, `app_fr.arb`, `app_it.arb`, `app_pt.arb`,
      `app_ru.arb`.
- [ ] T021 [US2] Add `test/core/api/api_error_test.dart` covering 401, 403
      registration-disabled, 403 account-disabled, 404 with/without key endpoint,
      422, 429, 5xx, timeout, malformed body.
- [ ] T022 [US2] **Test release gate** for branch `fix/127-api-error-mapping`.

**Checkpoint**: all later issues consume `ApiError`; no duplicated handlers.

---

## Phase 4: Login cleanup (#123, US1) — now trivial

**Goal**: One auth request, correct status mapping, no dead probes or preflight.

- [ ] T023 [US1] In `lib/services/auth_service.dart`, delete the endpoint
      list, `/auth/usr` special case, form-urlencoded branch and the
      `GET /api/v1/wallets` preflight; call only `POST /api/v1/auth`.
- [ ] T024 [US1] Map 401 → invalid credentials, 403 → server `detail`,
      429 → rate limited, 422 → validation, 5xx/timeout → server/network via
      `ApiError`.
- [ ] T025 [US1] Keep one `LoginResult` error path; remove the generic
      "Invalid username or password" fallback for non-401 failures and delete
      both synthetic-token branches (`session_*` and `new_user_*`) so no
      token-less 200/201 response can create a fake session before #122 lands.
- [ ] T026 [P] [US1] Add login strings to all seven ARBs.
- [ ] T027 [US1] Add `test/services/auth_service_test.dart` for one-request
      success, 401, 403, 429, 5xx, timeout and malformed response.
- [ ] T028 [US1] **Test release gate** for branch `fix/123-login-single-endpoint`
      against a 1.7.1 instance and a 1.6.x instance.

**Checkpoint**: login has one happy-path request and distinct errors; #122 can
intercept the 2FA body.

---

## Phase 5: Registration-disabled message (#124, US2) — absorbed into #127

> **Absorbed into #127.** The registration-disabled classification and message
> ship with the central error taxonomy, so this phase has no separate branch.
> The tasks are kept for traceability.

- [ ] T029 [US2] In `lib/services/auth_service.dart`, stop `_trySignupMethods`
      on the first explicit 403 from `/api/v1/auth/register`; continue only on
      404/405.
- [ ] T030 [US2] Return `ApiErrorKind.registrationDisabled` and preserve the
      server `detail`; do not follow with `/api/v1/users`.
- [ ] T031 [US2] Show the actionable message in `lib/screens/5signup_screen.dart`
      ("server does not allow public registration; ask for an invitation or sign
      in with an existing account").
- [ ] T032 [P] [US2] Add the message to all seven ARBs.
- [ ] T033 [US2] Add a signup test: 403 stops after one request; 200 still
      succeeds.
- [ ] T034 [US2] **Test release gate** for `fix/124-registration-disabled` on a
      1.7.1 default instance and on one with registration enabled.

---

## Phase 6: Session revocation and server version (#126 + #128, US3/US4)

- [ ] T035 [US3] Add `SessionEndReason` and a single logout path in
      `lib/services/auth_service.dart`; `logout()` deletes only session keys,
      not `deleteAll()`.
- [ ] T036 [US3] In `lib/providers/auth_provider.dart`, clear the session only
      on explicit 401/403/422; keep it on timeout/5xx and expose a retry.
- [ ] T037 [US3] Show the reason on `lib/screens/4login_screen.dart`: token
      revoked/server upgrade, account disabled, password changed, user logout.
- [ ] T038 [P] [US3] Add reason strings to all seven ARBs.
- [ ] T039 [P] [US4] Add `lib/models/server_info.dart` and a `getServerVersion`
      call using `apiCall` in `lib/providers/server_provider.dart` (or a small
      `ServerInfoService`).
- [ ] T040 [US4] Call `GET /api/v1/status` once after login/session restore with
      a short timeout; persist per server in `SharedPreferences`; never block.
- [ ] T041 [US4] Show the version in Settings/About and include it in
      diagnostics; hide gracefully when absent.
- [ ] T042 [US3] Tests: 401/403 clear with reason, 500/timeout keep session,
      version failure is non-fatal.
- [ ] T043 **Test release gate** (one branch or two) for
      `fix/126-session-revocation` and `feat/128-server-version`.

**Checkpoint**: JWT rotation after 1.7.1 produces an explained re-login; 5xx does
not log the user out.

---

## Phase 7: 2FA login and enrollment (#122, US1) — largest

**Goal**: Real 2FA flow, no synthetic tokens.

- [ ] T044 [US1] Extend `LoginResult` in `lib/services/auth_service.dart` with
      `requiresTwoFactor(challengeToken, enrollmentRequired)` (synthetic-token
      branches are already removed in T025 / #123).
- [ ] T045 [US1] Parse `Set-Cookie: two_factor_challenge` in one method; keep it
      in memory with a 5-minute expiry; never persist it.
- [ ] T046 [US1] Discard any response with neither `access_token` nor
      `two_factor_required` as a malformed success.
- [ ] T047 [US1] Add 2FA service methods: `verifyTwoFactor(code)`,
      `startTwoFactorSetup()`, `confirmTwoFactor(code)` using
      `Authorization: Bearer <challenge>` and `POST /api/v1/auth/2fa/*`.
- [ ] T048 [US1] Add `lib/screens/4b_two_factor_screen.dart`: 6-digit input,
      retry on wrong code, back-to-login, expiry handling, QR + secret +
      recovery-codes confirmation for enrollment.
- [ ] T049 [US1] Wire `lib/providers/auth_provider.dart`:
      `login → requiresTwoFactor → screen → verify/confirm → save real session`.
- [ ] T050 [US1] Update signup handling so a 2FA-required signup enters the same
      flow; never persist `new_user_*`.
- [ ] T051 [P] [US1] Add all 2FA strings to the seven ARBs.
- [ ] T052 [US1] Tests: 2FA-off unchanged, verify success, wrong code, expired
      challenge, enrollment setup/confirm, signup 2FA, malformed 200.
- [ ] T053 [US1] **Test release gate** for `feat/122-two-factor-auth` with 2FA
      off, enrolled, mandatory, and enrollment-required accounts.

**Checkpoint**: no code path can create `session_*` or `new_user_*`; 2FA reaches
a real wallet.

---

## Phase 8: Wallet-key rotation recovery (#125, US3)

- [ ] T054 [US3] Add `initializeWallets(..., bool force = false)` and a
      `reloadWallets()` in `lib/providers/wallet_provider.dart`; never mark
      initialized on failure.
- [ ] T055 [US3] Preserve the preferred wallet by id when it still exists.
- [ ] T056 [US3] In `lib/services/wallet_service.dart`, classify a 404 on a
      key-authenticated wallet endpoint as `walletKeyStale` using the endpoint
      context (not every 404).
- [ ] T057 [US3] In `refreshPrimaryBalance`, `getWalletTransactions` and other
      key operations, on `walletKeyStale`: refresh once, retry once, then show
      the recovery message. No loops, no credential deletion.
- [ ] T058 [P] [US3] If the Invoice Key QR screen exists (PR #99), warn that the
      QR must be regenerated after rotation.
- [ ] T059 [P] [US3] Add recovery strings to all seven ARBs.
- [ ] T060 [US3] Tests for stale-key classify, one-refresh/one-retry limit,
      preserved preferred wallet, and no local deletion.
- [ ] T061 [US3] **Test release gate** for `fix/125-wallet-key-rotation`,
      including a real `reset-keys` on the test instance.

**Checkpoint**: key reset recovers without app restart and without data loss.

---

## Phase 9: Least-privilege reads (#131, US2)

- [ ] T062 [US2] Inventory read operations in `lib/services/wallet_service.dart`
      and `lib/services/invoice_service.dart` and match them to LNbits
      key requirements.
- [ ] T063 [US2] Use `inKey` for reads that accept the invoice key (for example
      `GET /api/v1/wallet`); keep `adminKey` for writes.
- [ ] T064 [US2] Fall back to `adminKey` only when the server rejects the invoice
      key on an endpoint that genuinely requires admin; log the fallback without
      keys.
- [ ] T065 [P] [US2] Ensure `WalletInfo` parsing keeps both keys and never
      substitutes one for the other.
- [ ] T066 [US2] Tests for key selection per operation and fallback behavior.
- [ ] T067 [US2] **Test release gate** for `fix/131-invoice-key-reads`.

**Checkpoint**: normal reads no longer expose admin privileges.

---

## Phase 10: Password storage migration (#129, US2)

- [ ] T068 [US2] Remove password persistence from
      `lib/services/user_credentials_service.dart`; keep username/server and
      session token only.
- [ ] T069 [US2] Replace "remember password" in `lib/screens/4login_screen.dart`
      with "keep me signed in" backed by the token.
- [ ] T070 [US2] On first successful login after upgrade, migrate non-secret
      saved account identities (usernames and server URLs) before deleting
      legacy `saved_users_list` and `master_encryption_key` from
      `SharedPreferences`.
- [ ] T071 [US2] Remove password/salt/hash prints.
- [ ] T072 [P] [US2] Update strings in all seven ARBs.
- [ ] T073 [US2] Tests: no password written, legacy data removed, session still
      restores.
- [ ] T074 [US2] **Test release gate** for
      `security/129-remove-password-storage`, including upgrade from v0.5.0 with
      saved credentials.

**Checkpoint**: no reversible password remains on device.

---

## Phase 11: Final validation and PRs

- [ ] T075 Review `spec.md`, `plan.md` and `tasks.md` for consistency with the
      canonical order and with `contracts/lnbits-api.md`; resolve differences.
- [ ] T076 [P] Confirm all seven ARBs contain the new keys and no locale was
      skipped.
- [ ] T077 [P] Confirm no `print`/log includes keys, tokens, cookies or
      passwords.
- [ ] T078 For each confirmed branch, open a PR to `lachispame/lachispa` with
      the issue number, the APK build/tag or local build used, and the
      device/Android version.
- [ ] T079 Do not merge. Address review feedback and publish a new test release
      for each code change.

---

## Dependencies and parallelization

```text
T002/T004/T007 (docs) ─┬─ T008-T013 (#130)  ── easiest, independent
                       └─ T014-T022 (#127, includes #124) ── foundation
                                            ├─ T023-T028 (#123)
                                            ├─ T035-T043 (#126/#128)
                                            ├─ T044-T053 (#122) after #123/#127
                                            ├─ T054-T061 (#125) after #122
                                            └─ T062-T067 (#131) after #125
T068-T074 (#129) ── separate migration review, after #122 session flow
```

- `[P]` tasks touch different files and may be done together on one branch.
- One feature per test release to keep device feedback unambiguous.
- #128 may be merged with #126 or shipped alone; it has no dependency on the
  auth hotfix.
- #132 (remove Boltz screen) is resolved in #135; the non-LNbits backlog is
  outside this feature and tracked separately.

## Out of scope

- Server-side LNbits settings, enabling registration, resetting production keys.
- New payment protocols or BOLT11 redesign.
- Remote cancellation/deletion of invoices; history hiding stays local.

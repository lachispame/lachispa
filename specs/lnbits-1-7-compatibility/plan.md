# Implementation Plan: LNbits 1.7.x Compatibility

**Date**: 2026-12-10 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/lnbits-1-7-compatibility/spec.md`

## Summary

Make LaChispa's authentication, session recovery, wallet-key recovery and error
messaging compatible with LNbits 1.7.x (including mandatory 2FA, closed public
registration, JWT secret rotation and wallet-key rotation), without changing
BOLT11 payment behavior or LNbits server settings.

The work is delivered as a sequence of small branches. Each branch is built as
a debug-signed `arm64-v8a` APK (in CI or locally), installed and tested on a
device, and only then proposed as a PR to `lachispame/lachispa`. The canonical
order is defined in [spec.md](./spec.md#delivery-order-and-issue-triage).

## Technical Context

**Language/Version**: Dart 3.11.5+ / Flutter 3.41.9 (stable)

**Primary Dependencies**: `dio` 5.x, `provider` 6.x, `flutter_secure_storage`
9.x, `shared_preferences` 2.x, `flutter_localizations` / `intl`, `qr_flutter`

**Storage**: `flutter_secure_storage` (Android Keystore /
`EncryptedSharedPreferences`, iOS Keychain) for session token, server, username,
wallet keys, and opt-in remembered passwords (`#129`); `shared_preferences` only
for non-sensitive preferences and non-secret account metadata (`saved_accounts_v2`,
selected server, theme, language, UI state). Reversible password storage in
`shared_preferences` is forbidden.

**Testing**: Unit/widget tests live beside the code (`*.test.dart`/`test/`) and
are run by CI, the maintainer, or the contributor. The Android acceptance
evidence is a debug-signed `arm64-v8a` APK installed on a device.

**Target Platform**: Android APK is the release priority (`arm64-v8a` test
builds); all changes stay in shared Flutter code and must remain analyzable for
the other supported platforms (iOS, web, desktop).

**Project Type**: Mobile Flutter application (single project), LNbits as
external HTTP backend.

**Performance Goals**: Login performs one auth request in the happy path.
Version lookup and 2FA status checks are best-effort and must not block startup
for more than a short timeout.

**Constraints**:

- No new dependency if the SDK or existing packages can do the job; 2FA
  challenge uses manual `Set-Cookie` parsing in one place rather than adding a
  cookie jar.
- Preserve LNbits 1.6.x compatibility for endpoints shared with 1.7.x.
- New user-facing strings in all seven locales (`es`, `en`, `de`, `fr`, `it`,
  `pt`, `ru`); `app_es.arb` is the template.

**Scale/Scope**: ~10 issues (#122–#131), 4 user stories, concentrated in
`lib/services/`, `lib/providers/`, `lib/screens/`, `lib/core/`, `lib/l10n/`.

## Engineering Principles Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design. See
[`AGENTS.md`](../../AGENTS.md) for the repository principles.*

| Principle | Gate | Status |
|---|---|---|
| User and payment correctness | No synthetic tokens or success states; payments unchanged | PASS — spec FR-002/FR-011 |
| Verify backend contracts | Contracts checked against LNbits 1.7.1 source | PASS — see `contracts/lnbits-api.md` and `research.md` |
| Security by default | Least-privilege keys, redacted logs, no reversible password storage (opt-in passwords in `FlutterSecureStorage` only) | PASS — issues #129–#131 in scope |
| Test behavior at boundaries | 401/403/404/429/5xx/timeout/2FA/stale-key cases covered | PASS — tasks include focused tests |
| Incremental, localized changes | One branch per issue, seven locales, shared Flutter code | PASS — tasks and delivery order |

No violations of the repository principles. Complexity is justified by the
external, independently versioned backend; the alternative (feature-detect by
response shape with no error taxonomy) is precisely the current fragile design.

## Project Structure

### Documentation (this feature)

```text
specs/lnbits-1-7-compatibility/
├── spec.md
├── plan.md                  # this file
├── research.md              # verified backend decisions
├── data-model.md            # session, 2FA challenge, API error, server info
├── quickstart.md            # device test matrix and release flow
└── contracts/
    └── lnbits-api.md        # verified LNbits endpoints and error shapes
```

### Source Code (repository root)

```text
lib/
├── core/
│   ├── api/
│   │   ├── api_client.dart      # single Dio configuration + apiCall helper
│   │   └── api_error.dart       # ApiError / ApiErrorKind taxonomy
│   └── utils/
│       ├── proxy_config.dart
│       └── validators.dart
├── models/
│   ├── wallet_info.dart
│   └── server_info.dart         # new: version/status model
├── providers/
│   ├── auth_provider.dart
│   ├── server_provider.dart
│   └── wallet_provider.dart
├── screens/
│   ├── 4login_screen.dart
│   ├── 5signup_screen.dart
│   ├── 13two_factor_screen.dart # verify + enrollment (2FA TOTP)
│   └── ...
├── services/
│   ├── auth_service.dart
│   ├── wallet_service.dart
│   ├── invoice_service.dart
│   └── user_credentials_service.dart
└── l10n/
    ├── app_es.arb                # template
    ├── app_en.arb
    └── ... (7 locales)
```

**Structure Decision**: Keep the existing Flutter app structure. Add one
`lib/core/api/` layer so transport and error normalization are shared instead of
duplicated in each service. Keep UI in existing screens/providers.

## Delivery Strategy

The canonical order and rationale live in
[spec.md](./spec.md#delivery-order-and-issue-triage); this plan does not repeat
them. Each step is its own branch and build. Independent items (#128, #129) may
run in parallel, but only one feature should be under device test at a time to
keep feedback clear.

## Phase 0 — Research (completed)

See `research.md`. Key decisions:

- Manual `Set-Cookie` parsing for `two_factor_challenge`; no cookie-manager
  dependency. Challenge is memory-only and accepts `Authorization: Bearer`.
- Single login endpoint `POST /api/v1/auth`; verified present in 1.6.x/1.7.x.
- `GET /api/v1/status` returns `version` for authenticated accounts; best-effort
  and non-blocking.
- A 404 on a key-authenticated wallet endpoint is a *candidate* stale key, not a
  universal rotation signal; classify with endpoint context.
- Local invoice-history hiding is not server-side cancellation; do not invent a
  DELETE endpoint.

## Phase 1 — Design

- `data-model.md`: session, two-factor challenge, API error, server info and
  wallet credential state transitions.
- `contracts/lnbits-api.md`: request/response/error contracts for the endpoints
  LaChispa uses.
- `quickstart.md`: LNbits test matrix and Android device test flow.

## Phase 2 — Tasks

The ordered work breakdown lives in issues #122–#131 and their pull requests;
this plan keeps only the approved technical approach.

## Complexity Tracking

No violations to justify.

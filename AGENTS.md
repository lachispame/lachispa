# Agent guide

## Project context

LaChispa is a Flutter/Dart Lightning wallet. LNbits is an external backend; the
Android APK is the immediate release priority, while shared changes must preserve
the other supported Flutter platforms.

Before implementing backend-facing work, read the feature documents in
`specs/lnbits-1-7-compatibility/`:

- `spec.md` for scope, acceptance criteria, issue/PR triage and the canonical
  delivery order.
- `plan.md`, `research.md`, `data-model.md` and `contracts/lnbits-api.md` for the
  approved technical approach and verified backend contracts.
- `tasks.md` for the ordered work items.

Treat issue descriptions as evidence and proposals, not as verified API
contracts. Confirm endpoint paths, request/response shapes, authentication
requirements, and version compatibility against the LNbits source or a
controlled test instance before relying on them. Use the
[`v1.7.1` tag of `lnbits/lnbits`](https://github.com/lnbits/lnbits/tree/v1.7.1)
as the reference and confirm the version before citing it.

## Engineering principles

- Never treat HTTP 200 as authenticated unless the response contains a real
  access token or the app enters an explicit challenge flow. Never fabricate
  session or API tokens.
- Keep 2FA challenges short-lived and in memory; do not persist them.
- Do not clear a valid local session because of a timeout, network failure, or
  server 5xx. Distinguish those from an explicit authentication rejection.
- Keep wallet keys and payment data intact during session or key-rotation
  recovery. Retry a recoverable operation at most once.
- Use the least-privileged LNbits key appropriate to each operation. Never log
  API keys, JWTs, passwords, cookies, or request/response bodies that may
  contain them.
- Localize new user-facing messages in every supported locale under `lib/l10n/`
  (`es`, `en`, `de`, `fr`, `it`, `pt`, `ru`) and keep generated localization
  files consistent. `app_es.arb` is the template ARB.
- Prefer existing providers, services, models, and error-handling conventions.
  Keep API transport concerns out of widgets.
- Add focused tests for changed behavior, especially login states, HTTP error
  mapping, recovery/retry limits, and key selection.
- Keep changes scoped to the issue/spec. Do not silently change LNbits server
  settings or payment semantics.

## Branches, validation and PRs

1. Create one branch per issue or feature from the current `main`, using the
   existing style: `fix/<issue>-<slug>`, `feat/<issue>-<slug>`, `docs/<slug>`,
   `ci/<slug>`.
2. Implement the scoped change and commit with `type(scope): description`
   (Conventional Commits).
3. Validate the change. Android acceptance evidence is a debug-signed
   `arm64-v8a` APK installed on a device; a contributor may build it from their
   own fork (for example with a CI test-release workflow) since the repository
   does not include one. Maintainers may also build and run analysis locally.
4. Open a pull request against `lachispame/lachispa` (`origin`) with the issue
   number, what changed and why, and the APK/build evidence used. Do not merge
   it yourself.
5. Address review feedback on the same branch; code changes require new build
   evidence.

Never push directly to `main`. Never create a final tag/release, change the
version, or publish to stores without explicit instruction.

## Validation checklist

- Review generated localization keys and all seven ARB files.
- Verify no secret appears in logs, debug prints, or committed files.
- For API work, cover successful and failure responses in the code paths,
  including LNbits 1.6.x compatibility where the endpoint is shared with 1.7.x.
- Confirm the device install of the built APK is the acceptance evidence for
  Android behavior.

## Specs

Specifications live under `specs/<feature>/`. For a substantial change, update
its specification before planning the implementation, keep user journeys,
acceptance scenarios and success criteria testable, and record verified backend
contracts under `specs/<feature>/contracts/`.

The current feature is `specs/lnbits-1-7-compatibility/` and covers issues
#122–#132. Issue #121 is the umbrella analysis, not a separate implementation.

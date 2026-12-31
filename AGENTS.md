# Agent guide

## Project context

LaChispa is a Flutter/Dart Lightning wallet. LNbits is an external backend; the
Android APK is the immediate release priority, while shared changes must preserve
the other supported Flutter platforms.

Before implementing backend-facing work, read the feature documents in
`specs/lnbits-1-7-compatibility/`:

- `spec.md` for scope, acceptance criteria, issue triage and the canonical
  delivery order.
- `plan.md`, `research.md`, `data-model.md` and `contracts/lnbits-api.md` for the
  approved technical approach and verified backend contracts.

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
- For UI work, follow [`style.md`](style.md): read colors from
  `context.tokens`, build actions with `AppPrimaryButton` /
  `AppSecondaryButton` (one action spans the full width; a cancel + confirm
  pair shares the width equally and stacks when a label does not fit; never
  Material's default right-aligned dialog actions), and check new screens and
  strings in ES and a long locale (DE or RU) so no title, label or helper text
  is truncated. Messages must match what the user is doing.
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
3. Validate the change. Every pull request against `main` runs
   `.github/workflows/pr-checks.yml`: localization sync, `flutter analyze`
   (errors only, for now), `flutter test`, a web build, and a debug-signed
   `arm64-v8a` APK uploaded as a workflow artifact. Android acceptance evidence
   is that APK (or an equivalent one) installed on a device. Maintainers may
   also build and run analysis locally.
4. Open a pull request against `lachispame/lachispa` (`origin`) and fill in
   every section of `.github/pull_request_template.md` (see "Pull request
   description" below). Do not merge it yourself.
5. Address review feedback on the same branch. Green PR checks on the latest
   commit are enough for follow-up changes that do not alter Android runtime
   behavior (copy, localization, refactors, tests, docs, minor UI adjustments).
   A new on-device test of the latest commit is still required for the first
   submission and whenever a change touches login/session, payments, wallet
   keys, native plugins or permissions, or Android build configuration
   (Gradle/AGP, manifest).

Never push directly to `main`. Never create a final tag/release, change the
version, or publish to stores without explicit instruction.

## Pull request description

The template is a guide for reviewers, not a gate: a reviewer asks for what is
missing instead of closing the pull request. Write sections that are not
applicable as such (`No visible change`, `No app flow`) rather than deleting
them.

- **Manual testing** is the core of the description. Each numbered step is one
  action with an `Expected:` line a reviewer can observe in the app (a screen, a
  message, a balance, a button enabled or hidden). "The provider is more robust"
  is not a step.
- **For a fix**, one step is marked **(fails on `main`)** and says what `main`
  does instead; without it, the pull request has not shown that the bug exists.
- Every procedure has at least one **Regression** step on a neighbouring flow
  named under **Blast radius**, so it has at least two steps.
- A change to anything persisted (session, wallets, keys, preferences) quits and
  relaunches the app, and says whether it was tested as an upgrade of an install
  made by `main`.
- A change with no app flow (CI, scripts, tests only) runs the command or
  workflow instead, and each `Expected:` line names its output or run result.
- If you could not build or run the app, say so instead of claiming results.

## Validation checklist

- Review generated localization keys and all seven ARB files.
- For UI changes, check the affected screens in ES and a long locale (DE or
  RU), and in all four themes, against `style.md`.
- Verify no secret appears in logs, debug prints, or committed files.
- For API work, cover successful and failure responses in the code paths,
  including LNbits 1.6.x compatibility where the endpoint is shared with 1.7.x.
- Confirm PR checks are green on the latest commit, and that a device install of
  the built APK backs any Android behavior change that step 5 above requires to
  be tested on a device.

## Specs

Specifications live under `specs/<feature>/`. For a substantial change, update
its specification before planning the implementation, keep user journeys,
acceptance scenarios and success criteria testable, and record verified backend
contracts under `specs/<feature>/contracts/`.

The LNbits 1.7.x compatibility specification lives in
`specs/lnbits-1-7-compatibility/` and covers issues #122–#131 (all implemented
and merged into `main`; umbrella #121 closed).

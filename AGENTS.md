# Agent guide

## Project context

LaChispa is a Flutter/Dart Lightning wallet. LNbits is an external backend; the
Android APK is the immediate release priority, while shared changes must preserve
the other supported Flutter platforms.

Before implementing backend-facing work, read:

- `.specify/memory/constitution.md` for project-wide engineering principles.
- `specs/lnbits-1-7-compatibility/spec.md` for the LNbits 1.7.x compatibility
  scope, acceptance criteria, and issue/PR triage.
- `specs/lnbits-1-7-compatibility/plan.md` and `tasks.md` for the approved
  technical approach and ordered work items.

Treat issue descriptions as evidence and proposals, not as verified API
contracts. Confirm endpoint paths, request/response shapes, authentication
requirements, and version compatibility against the LNbits source or a
controlled test instance before relying on them. The local LNbits reference
checkout, when present, is `/home/islabtc/lachispalnbits/lnbits` (1.7.1 at the
time this guide was written); confirm its version before citing it.

## Non-negotiable delivery workflow

**Nothing is compiled locally.** The developer builds and tests releases on
GitHub, not on this machine.

- Do NOT run `flutter build`, `flutter run`, `flutter test`, Gradle, or any
  command that produces an APK/AAB/desktop/web bundle.
- Do NOT claim that a change was verified by a local build. There is no local
  build evidence.
- The only build evidence is a GitHub Actions release that the user installs
  and tests on a device.
- Create one branch per issue or feature from the current `main`.
- Push the branch and let the test-release workflow produce a **debug-signed
  `arm64-v8a` APK** as a GitHub prerelease. The user tests that release.
- Only after the user confirms the tested release works, open a pull request
  against `lachispame/lachispa` (`origin`). Do not merge it yourself.
- Never push directly to `main`. Never create a final tag/release, change the
  version, or publish to stores without explicit instruction.
- Keep branch names in the existing style: `fix/<issue>-<slug>`,
  `feat/<issue>-<slug>`, `docs/<slug>`, `ci/<slug>`.
- Commits follow `type(scope): description` (Conventional Commits).

Static review is still expected: read the diff carefully, check imports, types,
null-safety, localization keys, and platform impact. If a lightweight,
non-compiling formatter is available (`dart format`), it may be used, but CI and
the user's device test remain the source of truth.

## Required engineering practices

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
- Add focused tests for changed behavior in the same branch, especially login
  states, HTTP error mapping, recovery/retry limits, and key selection. CI or
  the user runs them; do not run them locally.
- Keep changes scoped to the issue/spec. Do not silently change LNbits server
  settings or payment semantics.

## Branches, CI releases and PRs

The expected loop for every change is:

1. Create the branch from `main` and implement the scoped change.
2. Push the branch.
3. Run the **Test release (arm64-v8a)** workflow **in the maintainer's fork**
   (`Delgado74/lachispa`, workflow `main`), passing the branch name as input.
   This workflow is personal tooling: it lives only in the fork's `main` and is
   **never** committed to a feature branch or included in an upstream PR.
4. Send the prerelease link to the user. Wait for device-test confirmation.
5. If the user confirms, open the PR against `lachispame/lachispa` with:
   - the issue number,
   - what changed and why,
   - the tested prerelease tag/link,
   - explicit note that it was validated on the CI-built APK, not locally.
6. Address review feedback on the same branch; a new test release is required
   after code changes.

Do not create a test release for documentation-only changes unless the user
asks for one.

## Spec-driven implementation

Use the GitHub Spec Kit structure in `.specify/` and `specs/`. Spec Kit is
initialized for both GitHub Copilot and opencode:

- Copilot skills: `.github/skills/speckit-*` (invoke as `/speckit-specify`,
  `/speckit-plan`, `/speckit-tasks`, `/speckit-implement`, ...).
- opencode commands: `.opencode/commands/speckit.*.md` (invoke with
  `/speckit.specify`, `/speckit.plan`, `/speckit.tasks`, ...).

For each substantial change:

1. Create or update its specification before planning the implementation; keep
   user journeys, acceptance scenarios, and measurable success criteria
   testable.
2. Produce `plan.md` and `tasks.md` from the Spec Kit templates.
3. Record verified backend contracts under `specs/<feature>/contracts/`.
4. Keep the issue/PR traceable to the spec and its tasks.

The current feature is `specs/lnbits-1-7-compatibility/` and covers issues
#122–#132. Issue #121 is the umbrella analysis, not a separate implementation.

## Validation

Because builds happen only on GitHub:

- Review generated localization keys and all seven ARB files.
- Verify no secret appears in logs, debug prints, or committed files.
- For API work, cover successful and failure responses in the code paths,
  including LNbits 1.6.x compatibility where the endpoint is shared with 1.7.x.
- The user's install of the test-release APK is the acceptance evidence for
  Android behavior.

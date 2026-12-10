# LaChispa Constitution

## Core Principles

### I. User and payment correctness
Authentication, wallet balances, invoice creation, and payment results must
reflect authoritative server responses. Never invent a successful session or
payment state to make the interface appear successful.

### II. Verify backend contracts
LNbits is independently versioned and configured by operators. Confirm API
paths, payloads, response shapes, and key permissions before changing client
behavior. Preserve compatibility with supported older instances unless the
specification explicitly removes it.

### III. Security by default
Use the least-privileged key for each operation. Keep credentials and temporary
challenges in appropriate storage, redact secrets from logs, and avoid
unnecessary persistence or transmission of sensitive data.

### IV. Test behavior at boundaries
Tests should cover user-visible acceptance criteria and API boundaries,
including invalid credentials, 2FA challenges, disabled registration, stale
keys, timeouts, and server errors. Do not log out or retry destructive
operations on transient failures.

### V. Incremental, localized changes
Prefer small changes that can be independently verified and released. Preserve
the existing Flutter architecture and supported platforms. All new user-facing
text must be localized in the supported languages.

## Additional Constraints

- The application is Flutter/Dart; LNbits is an external service and is not
  changed by client-side work.
- Android APK compatibility is the near-term priority, but shared application
  code should remain cross-platform.
- Do not add a dependency when the existing SDK or project patterns can solve
  the problem safely.
- Do not claim that hiding a pending invoice locally cancels it on the LNbits
  server; distinguish local history presentation from server-side payment
  state.

## Development Workflow

- Use the GitHub Spec Kit specification structure: project principles live in
  this file, and feature requirements live in `specs/<feature>/spec.md`.
- Define independently testable user journeys and acceptance scenarios before
  implementation.
- Keep changes traceable to an issue and the spec. Update the spec when scope
  or verified backend behavior changes.
- Run focused tests and `flutter analyze` for code changes. Review generated
  localization output and platform impact where applicable.

## Governance

This constitution governs implementation decisions alongside repository
instructions. If an issue proposal conflicts with verified backend behavior or
these security principles, preserve correct and secure behavior and document
the discrepancy. Amend this document when project-wide principles change;
feature-specific decisions belong in the relevant specification.

**Version**: 1.0 | **Ratified**: 2026-12-07 | **Last Amended**: 2026-12-07


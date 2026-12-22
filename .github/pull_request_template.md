## Linked issue

Closes #

## Type

<!-- One of: fix, feat, refactor, docs, test, chore, perf, ci -->

## What changes and why

<!-- Two to five sentences. What behaviour changes, and for whom. -->

## Affected flow

<!-- Which screens and user actions (login, 2FA, create/import wallet,
send, receive, scan QR, LNURL/Lightning address, vouchers, settings...)
and where that behaviour lives: screens (`lib/screens/`), widgets
(`lib/widgets/`), providers (`lib/providers/`), services or API client
(`lib/services/`, `lib/core/`). -->

## Blast radius

<!-- What else reads or writes the state you changed, and why is it not
broken? Consider: stored session, wallets and keys (secure storage,
preferences) and existing installs upgrading; login/2FA and session
recovery; payment flows; the other platforms (web build, desktop);
themes (dark, light, Pizza Day); localization keys. -->

## Manual testing

<!-- Required. Numbered steps a reviewer can follow, each with an
`Expected:` line showing an observable result. For a fix, one step is
marked **(fails on `main`)** and says what `main` does instead. Add at
least one Regression step on a neighbouring flow. A change to anything
persisted includes quitting and relaunching the app. No app flow (CI,
scripts, tests only): the steps run the command or workflow instead and
name its output. -->

### Setup

<!-- APK used (PR checks artifact or other build) and device/Android
version; LNbits server and version; starting state (fresh install,
existing session...). -->

### Steps

1.

### Not covered

## Screenshots

<!-- Visible change: before (`main`) and after (this branch), same screen,
same data; every affected theme when colours or layout change; a short
recording for a flow. Otherwise write "No visible change". -->

## Automated tests

<!-- The tests you added and what each proves. For a fix: the test that
fails on `main`, or why none can. -->

## Checklist

- [ ] PR checks are green on the latest commit
- [ ] New or changed user-facing text: all 7 ARB files updated (`app_es.arb` is the template) and generated files committed
- [ ] No API keys, JWTs, passwords, cookies or sensitive bodies in logs or debug prints
- [ ] Timeouts, network failures and 5xx do not clear a valid session; recoverable operations retry at most once
- [ ] Behaviour or backend contract change: matching spec under `specs/` updated
- [ ] Scoped to the linked issue; no unrelated changes
- [ ] I ran the Manual testing steps myself and can explain every line of this diff

## AI assistance

<!-- Did you use AI tools, and for which parts? This is not a reason to
close; it tells the reviewer where to look harder. -->

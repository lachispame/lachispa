# Quickstart: LNbits 1.7.x Compatibility

## Golden rule

Build a debug-signed `arm64-v8a` APK (in CI or locally), install it on a device,
and confirm the behavior before opening a PR:

```text
branch → build debug APK → install on device → user confirms → PR to lachispame/lachispa
```

The repository does not include a test-release workflow. A contributor may build
and publish the APK from their own fork as optional tooling, but nothing in this
repository depends on that fork.

## 1. Prepare an LNbits test instance (operator side)

Use a disposable LNbits 1.7.1 instance. Do not test destructive operations
against a production node.

| Scenario | Setup |
|---|---|
| No 2FA | 2FA disabled |
| 2FA enrolled | enable 2FA, enroll an authenticator |
| 2FA mandatory | `lnbits_two_factor_mandatory=true`, account enrolled and not |
| Registration closed | 1.7 defaults (`allow_new_accounts=false`) |
| Registration open | Admin UI → Security → allow new accounts |
| JWT rotation | restart 1.7.1 with a fresh auth secret / update from 1.7.0 |
| Wallet key rotation | superuser `POST /admin/api/v1/wallets/reset-keys` |
| Rate limit | repeat failed logins until 429 |
| Server down | stop the instance / point to an unreachable host |
| Old server | LNbits 1.6.x for backward compatibility |

Record the instance version from `GET /api/v1/status` before testing.

## 2. Build a test release

Produce a debug-signed `arm64-v8a` APK for the branch under test. Maintainers may
build locally; a contributor may use the manual test-release workflow in their
own fork as optional tooling (it is personal and is not part of this
repository).

Build the APK locally:

```sh
flutter build apk --debug --target-platform android-arm64
```

Install the APK on the test device:

```sh
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

The APK uses the debug keystore and the same `applicationId` defined in
`android/app/build.gradle.kts`, so `adb install -r` replaces an existing debug
build with the same signature and fails if a differently signed build is
already installed. Use a separate test device or Android user/work profile to
avoid disturbing a daily installation. Record the APK tag or local build used
for the PR.

## 3. Device test matrix

Run the rows that apply to the branch under test. For a full #122 release, run
all of them.

### Login

- [ ] No 2FA: valid credentials reach home with a real session; one auth request.
- [ ] Wrong password: clear "invalid credentials", not a connectivity error.
- [ ] 2FA verify: 6-digit code reaches home; wrong code shows an error and
      allows retry without re-entering the password.
- [ ] 2FA enrollment: QR/secret shown, first code confirms, recovery codes shown
      and acknowledged.
- [ ] Expired challenge: app returns to login with an explanation.
- [ ] 429: "too many attempts, wait" message.
- [ ] 5xx/timeout: server/connection message, session not corrupted.
- [ ] Malformed 200 without token and without 2FA: explicit failure, no fake
      `session_*` token.

### Registration

- [ ] Closed server: single request, "public registration disabled" message.
- [ ] Open server: signup completes and reaches home.
- [ ] 2FA-required signup: goes to the challenge flow, no fake `new_user_*`
      token.

### Session recovery

- [ ] Rotate the server JWT signing secret (for example by upgrading a 1.7.0
      instance that uses an auto-generated secret to 1.7.1, or by changing an
      explicit `AUTH_SECRET_KEY`): app explains and asks to sign in again;
      wallet keys survive.
- [ ] Kill network / return 5xx on startup: session is kept and app offers retry.
- [ ] Explicit 403 account disabled: explanatory message.

### Wallet-key rotation

- [ ] Reset keys on the server, reopen app: wallets/keys refresh automatically.
- [ ] With app open, trigger a key operation: one refresh + one retry recovers.
- [ ] If refresh fails: explanatory message, no credentials erased, no loop.

### Regression

- [ ] Create invoice, receive payment, send payment.
- [ ] Transaction history and fiat values still render.
- [ ] Lightning Address flow still works as before.
- [ ] Language switch shows the new strings in all seven locales.

## 4. Confirm and open the PR

Only after the user confirms the release:

```sh
gh pr create --repo lachispame/lachispa --base main --head <owner>:<branch> \
  --title "<type>(<scope>): <summary>" \
  --body "Closes #<issue>. Tested on <APK tag or local build> (arm64-v8a, debug-signed)."
```

Include the APK build/tag and the device/Android version used. Address review
feedback on the same branch; each code change needs new build evidence.

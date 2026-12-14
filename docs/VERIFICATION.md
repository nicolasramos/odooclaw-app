# Verification evidence per acceptance criterion (NRA-6112)

Status of each CA at delivery time. "Local" = verified by `flutter test`
against `tool/fake_gateway.dart`; "device" = needs a real Android device
or the `.21` staging environment, which is NOT available in this runtime.

| # | Criterion | Status | Evidence |
| --- | --- | --- | --- |
| CA1 | New user onboards with URL + credentials only | local | onboarding flow has no config file; one build, runtime config (`lib/config/environment.dart`) |
| CA2 | Password not persisted; server + session are | local | `TokenStore` has no password param; test `does NOT persist the password anywhere` |
| CA3 | Chat streams char-by-char | local | SSE parser tests + contract test `deltas before done` |
| CA4 | Mobile turn lands in the SAME session as the Odoo chatter | pending device | needs the real gateway (NRA-6107) + `sessions.sqlite` cross-check |
| CA5 | Expired token → 401, one bootstrap retry, no data leak | local | `SessionRecovery.renew()` (providers.dart): 401 → one silent bootstrap → else session cleared and onboarding asked; tests `ca5_recovery_test.dart` (renewal succeeds / dead cookie clears session) + `round3_blockers_test.dart` |
| CA6 | A user's token cannot see another's sessions | pending device | needs two real users on the same Odoo |
| CA7 | Artifacts open in-app and link to the real record | local | viewer renders `content_html` with JS disabled; "ver registro" carries `model`+`resId` into the embedded Odoo (record context, not a bare session) |
| CA8 | Artifact does not execute code | local | `setJavaScriptMode(JavaScriptMode.disabled)` in the viewer |
| CA9 | Jobs created in-app appear in the gateway and run | local (fake) | contract tests `creating a job`, `pauses a job`; real run needs NRA-6107 |
| CA10 | Pausing a job really stops it | local (fake) | contract test asserts `enabled=false`, `next_run_at_ms=null` |
| CA11 | Embedded Odoo opens already authenticated | spike pending | cookie seeding implemented (D6); needs a real device to measure |
| CA12 | A dictated request ends in the same thread | local | `VoiceService` + chat controller send to the same endpoint |
| CA13 | A push with the app closed opens the right session | local (parser) | deep-link tests; FCM delivery needs a Firebase project |
| CA14 | An unconfirmed message is not shown as sent | local | `failed` flag in `ChatMessage`; bubble shows "No enviado" |
| R7 | HTTPS-only (human triage 2026-12-10) | local | `cleartextTrafficPermitted="false"` (guarded by `https_only_onboarding_test.dart`); onboarding rejects non-HTTPS URLs with `InsecureUrlError` before any network call (`lib/core/url_policy.dart` + `url_policy_test.dart`: http/ftp/scheme-less/malformed rejected, https+port+case accepted, happy path still logs in) |

## What is NOT claimed

- **No device evidence yet.** This runtime has no Android device/emulator
  and no `.21` access. CA4, CA6, CA9-real, CA11 and CA13-real need the
  staging environment and a real device.
- **No iOS evidence.** Xcode is incomplete on this machine (spec §12).
- **No CI green.** The org's Flutter projects needed a self-hosted runner;
  not verified here.
- **NRA-6107 does not exist yet.** The app is built and tested against
  `tool/fake_gateway.dart`, which implements the contract in
  `docs/CONTRACT.md`. When the real gateway lands, the contract tests run
  against both and the fake is the referee.

## How to reproduce the local tests

```bash
flutter test          # 123 tests, all green
flutter analyze       # 0 errors/warnings; 7 info lints pre-existing on 8b7b46b (verified in a worktree)
flutter build apk --debug   # builds for Android (v1 target)
```
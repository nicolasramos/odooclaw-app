# OdooClaw App

Flutter mobile client for OdooClaw: chat with the agent, browse artifacts,
schedule jobs, and open the client's Odoo — all from one app configured at
runtime with the client's Odoo URL and credentials.

## What it is

One codebase, one build, runtime configuration. No per-client flavors: if a
client needs something different, it is configuration or it is not a client.

The app consumes the gateway surface defined in NRA-6107 (sessions,
streaming messages, artifacts, jobs). It never talks HTTP directly: every
request goes through `GatewayClient` (`lib/core/gateway_client.dart`) and
the SSE parser (`lib/core/sse.dart`), so a contract change only touches
those two files.

## Building

```bash
flutter pub get
flutter test              # 81 tests, all green
flutter analyze           # clean
flutter build apk --debug # Android (v1 target)
```

iOS is not buildable in this environment (incomplete Xcode); v1 ships as an
Android APK.

## Running against a real gateway

The app expects a gateway implementing `docs/CONTRACT.md`. Until NRA-6107
lands, `tool/fake_gateway.dart` is an executable stand-in:

```bash
dart tool/fake_gateway.dart --port 8790
```

## Structure

```
lib/
  main.dart, app.dart, router.dart, providers.dart
  config/environment.dart      # runtime constants, no secrets
  core/                         # gateway_client, sse, errors, deep_link, job_schedule
  data/                         # token_store, odoo_auth, models, push_service
  features/
    onboarding/                 # URL + credentials -> bootstrap (D2)
    chat/                       # streaming thread, voice, attachments (CA3, CA12, CA14)
    sessions/                   # session list (spec 5.3)
    artifacts/                  # list + viewer, JS disabled (CA7, CA8)
    jobs/                       # list, create, pause (CA9, CA10)
    odoo_embed/                 # webview with seeded session cookie (CA11, D6)
  l10n/                         # es/en ARB + generated localizations
test/                           # unit, widget and contract tests
tool/fake_gateway.dart          # contract referee while NRA-6107 does not exist
docs/CONTRACT.md                # what the app assumes about the gateway
docs/VERIFICATION.md            # evidence per acceptance criterion
```

## Key decisions (from the spec)

- **D2** — three-step auth: Odoo authenticate → bootstrap → persist. The
  password is never stored; the server, token and session cookie are.
- **D3** — the app never sends `user_id` or `workspace`; the gateway
  derives them from the token, so the mobile thread and the Odoo chatter
  land on the same session record by construction.
- **D4** — SSE streaming with an adapter; `done` is the only valid end.
- **D6** — embedded Odoo seeds the `session_id` cookie before first load.
- **D7** — artifacts render as HTML with JavaScript disabled.
- **D9** — push registers the device and resolves `odoooclaw://session/{id}`.
- **D12** — no offline writes; an unconfirmed message is shown as not sent.

See `docs/CONTRACT.md` for the full gateway contract and
`docs/VERIFICATION.md` for the evidence status of each criterion.
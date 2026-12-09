# Gateway contract (NRA-6112 app ↔ NRA-6107 gateway)

This document is what the app ASSUMES about the gateway. It is the referee
when the real implementation (NRA-6107) diverges: the app talks to the
gateway exclusively through `GatewayClient` (`lib/core/gateway_client.dart`)
and the SSE parser (`lib/core/sse.dart`), so a contract change only touches
those two files.

Base URL: the `gateway_url` returned by bootstrap. Auth: `Authorization:
Bearer <token>` on every request.

## Endpoints

### `GET /app/sessions`

```json
{ "sessions": [ { "id": "abc123", "user_id": "7", "workspace": "/data/ws",
  "channel": "app", "document": "S00042", "subject": "Presupuesto Pepita",
  "state": "open", "last_message": "…", "updated_at": "2026-12-08T10:00:00Z" } ] }
```

Sorted most-recent-first by the gateway; the app does not re-sort.

### `GET /app/sessions/{id}`

Single session object, same shape as one list item. 404 when unknown.

### `POST /app/sessions/{id}/message` (streaming, D4)

Request: `{ "text": "…" }` or `{ "audio_base64": "…" }` (voice, D5),
plus `client_message_id` (the app's UUID for the user message — D12:
the gateway uses it to deduplicate retries of an unconfirmed message).
Response: `text/event-stream` with `data: <json>` frames:

```
data: {"type":"delta","text":"…"}
data: {"type":"artifact","id":123,"name":"Presupuesto S00042"}
data: {"type":"done","session_id":"…","message_id":100}
data: {"type":"error","code":"…","message":"…"}
```

- `done` is the ONLY valid end of a turn (D12). A stream that ends without
  `done` is an incomplete turn, never "sent".
- Unknown event types are ignored by the app (forward compatibility).
- The app never sends `user_id` or `workspace`: the gateway derives both
  from the token (D3).

### `GET /app/sessions/{id}/artifacts`

```json
{ "artifacts": [ { "id": 123, "name": "…", "artifact_type": "document",
  "artifact_role": "quote", "created": "…", "record": {"model": "sale.order",
  "res_id": 42}, "content_html": "<p>…</p>", "content_truncated": false } ] }
```

- `content_html` is truncated by the gateway at 64 KB with
  `content_truncated: true` (D7); the app then opens the record in embedded
  Odoo instead of rendering the full HTML.
- The app renders `content_html` with JavaScript DISABLED (CA8).

### `GET /app/sessions/{id}/jobs`

```json
{ "jobs": [ { "id": "job1", "name": "…", "enabled": true,
  "schedule": {"expr": "0 9 * * *", "tz": "Europe/Madrid"},
  "payload": {"kind": "message", "message": "…", "channel": "app",
  "to": "7", "sessionId": "abc123"},
  "next_run_at_ms": 1796774202534, "state": "idle" } ] }
```

### `POST /app/sessions/{id}/jobs`

Request: `{ "name": "…", "schedule": {...}, "payload": {...} }`.
The app sets `payload.channel = "app"` and `payload.sessionId = <session>`
(D8). Response: the created job (201).

### `PATCH /app/sessions/{id}/jobs/{job_id}`

Request: `{ "enabled": false }` pauses (CA10). The gateway sets
`enabled=false` and `next_run_at_ms=null` (exactly what `CronService`
does when disabling). `{ "enabled": true }` resumes.

### `POST /app/bootstrap` (on the Odoo module, D2 step 2)

Carries the Odoo `session_id` cookie. Response:

```json
{ "gateway_url": "…", "token": "…", "expires_at": "…", "user_id": "7", "db": "…" }
```

### `POST /app/devices` (declared, D9 — NOT in NRA-6107 yet)

Request: `{ "token": "<fcm device token>" }`. Registers the device for
push. The app resolves `odoooclaw://session/{id}` from `data.session_id`
(CA13).

## Identity rules (D3)

- The app NEVER sends `user_id` or `workspace`.
- `user_id` is the `res.users.id` in decimal (what the Odoo channel
  produces today); `workspace` is the gateway's `agent.Workspace` path.
- This guarantees the mobile thread and the Odoo chatter land on the SAME
  `sessions.sqlite` record by construction.

## Error taxonomy (spec §8)

| HTTP | App error | Behaviour |
| --- | --- | --- |
| 401/403 | `UnauthorizedError` | retry bootstrap once (CA5), then ask password |
| 404 | `NotFoundError` | show not-found |
| 5xx | `GatewayError` | retry with backoff (CA14) |
| socket | `NetworkError` | offline queue with `client_message_id` (D12) |
| Odoo AccessDenied | `CredentialsError` | wrong-password message |
| Odoo db undefined | `DatabaseMissingError` | ask for the db name |
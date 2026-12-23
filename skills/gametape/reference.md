# Gametape API reference (for agents)

Base URL: `https://gametape.morphik.ai` (self-hosted deployments differ — respect
`$GAMETAPE_BASE_URL`). All endpoints are under `/api/v1` and speak JSON.

Authenticated endpoints require `Authorization: Bearer <token>`. Tokens are
long-lived device credentials minted by the passwordless auth flow below; they
don't expire but can be revoked server-side. A missing/invalid token returns:

```json
{"error": "unauthorized", "message": "Missing or invalid bearer token"}   // 401
```

Validation failures return `400` with `{"error": "<slug>", "message": "..."}`;
unknown resources return `404 {"error": "not_found"}`.

## Concepts

- **Chunk** — one recording interval from a device, normally about a minute:
  original video and optional analysis proxy per display, shared `.jsonl`
  metadata, and a manifest. After
  upload, a background job analyzes it into a structured `analysis` blob and a
  one-line `summary`. `status` is `"uploading"` until all files land, then
  `"complete"`; analysis happens after completion (`analyzed_at`/`analyzed`).
- **DSL action log** — one Pacific (`America/Los_Angeles`) calendar day
  rendered as a single flat, chronological plain-text log of everything the
  user did, assembled on demand from the day's analyzed chunks. No summaries,
  groupings, or reviews — one stream of timestamped actions.

## Auth (setup only)

### `POST /auth/request_code`

Body: `{"email": "user@example.com"}`. Answers `200 {"status": "ok"}` whether
or not the account already exists; a 6-digit single-use code is emailed
(valid ~10 minutes). Errors: `400 email_required`; a syntactically invalid
address currently returns `404 {"errors": {"detail": "Not Found"}}` (server
quirk — the intended `422 invalid_email` path is unreachable).

### `POST /auth/verify`

Body:

```json
{
  "email": "user@example.com",
  "code": "123456",
  "device_id": "coding-agent-myhost",   // required; stable per-device id
  "device_name": "Coding agent (myhost)",
  "platform": "agent"
}
```

`201`:

```json
{
  "token": "<plaintext bearer token — shown exactly once>",
  "user":   {"id": "<uuid>", "email": "..."},
  "device": {"id": "<uuid>", "name": "...", "hardware_id": "..."}
}
```

Errors: `400 device_id_required` / `email_and_code_required`,
`401 invalid_code`, `429 too_many_attempts`. Re-verifying with the same
`device_id` updates that device and **rotates its token** (the previous token
stops working) — it does not create a duplicate device.

## Reading data (Bearer auth, scoped to the token's user)

### `GET /chunks` — the source activity timeline

Query params (choose one windowing style):

| Param | Meaning |
|---|---|
| `date=YYYY-MM-DD` | One `America/Los_Angeles` calendar day |
| `from=ISO8601&to=ISO8601` | Explicit half-open UTC window `[from, to)`; must be provided together |
| *(neither)* | Today (Pacific) |
| `limit=N` | Max rows, default 1500, cap 5000 |

Rows are ordered oldest-first by `started_at`. Response:

```json
{
  "from": "2026-07-20T07:00:00Z",
  "to": "2026-07-21T07:00:00Z",
  "timezone": "America/Los_Angeles",
  "count": 412,
  "chunks": [
    {
      "id": "<uuid>",
      "chunk_key": "...",
      "started_at": "2026-07-20T17:03:12Z",
      "ended_at": "2026-07-20T17:04:12Z",
      "duration_seconds": 60.0,
      "key_events": 143,
      "mouse_events": 522,
      "status": "complete",
      "analyzed": true,
      "summary": "First extracted action, with a count of additional actions"
    }
  ]
}
```

These rows are deliberately lightweight — no `analysis` blob. Errors:
`400 bad_date` (`use YYYY-MM-DD`), `bad_range`, `bad_limit`.

### `GET /chunks/:id` — one chunk, full detail

`:id` is the chunk UUID. Returns everything in the timeline row plus:

```json
{
  "sample_count": 12,
  "recovered": false,
  "analyzed_at": "2026-07-20T17:06:01Z",
  "analysis_error": null,
  "analysis": { /* full structured LLM analysis — LARGE; includes per-display
                  descriptions of on-screen activity */ }
}
```

This is the heavyweight endpoint: budget for tens of KB per chunk. Fetch
individual chunks you've already selected from the timeline, not ranges.

### `GET /log` — one day's flat DSL action log

Query params: `date=YYYY-MM-DD` (one Pacific calendar day; defaults to today).
Response:

```json
{
  "date": "2026-07-20",
  "timezone": "America/Los_Angeles",
  "count": 412,
  "log": "# Gametape action log — 2026-07-20\n\n09:14:05-09:15:40   [VS Code > router.ex] edited the API router\n..."
}
```

`count` is the number of chunks in the window; `log` is the rendered
plain-text log. Line grammar (times are Pacific local time):

```
HH:MM:SS            [App] action                       # instantaneous
HH:MM:SS-HH:MM:SS   [App > context] action             # spanning action
                    | verbatim text payload            # "|"-indented lines
HH:MM:SS-HH:MM:SS   (idle / away)                      # recorded, no input
HH:MM:SS-HH:MM:SS   (not recording)                    # hole between chunks
HH:MM:SS-HH:MM:SS   (not yet analyzed)                 # analysis pending
```

`context` is a window / document / page within the app; verbatim on-screen or
typed text follows its action on `|`-prefixed indented lines. An action that
spans chunk boundaries appears once with the full time span. Errors:
`400 bad_date` (`use YYYY-MM-DD`).

### `GET /health`

Unauthenticated liveness probe.

## Write surface (do not use)

`PUT /chunks/:chunk_id/files/:filename` ingests recording uploads from the
recorder app. Agent tokens *can* call it — there are no scoped read-only
tokens yet — but agents must never write; treat this API as read-only.

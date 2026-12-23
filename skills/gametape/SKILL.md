---
name: gametape
description: Query the user's Gametape activity data through its HTTPS API, including daily action logs, per-minute screen recordings, and chunk analyses. Use when the user asks what they worked on, their screen or activity history, or time spent, or wants to set up Gametape access for their agent.
---

# Gametape data access

Gametape continuously records the user's displays plus activity metadata,
uploads them as ~1-minute **chunks**, extracts semantic action records from
each chunk with a vision model, and renders every day as one flat,
chronological **DSL action log**. This skill lets you read all of that through
the backend's authenticated JSON API.

- Base URL: `https://gametape.morphik.ai` (override with `$GAMETAPE_BASE_URL`)
- Auth: `Authorization: Bearer <token>`; the token lives in
  `~/.config/gametape/token` (override with `$GAMETAPE_TOKEN_FILE` or
  `$GAMETAPE_TOKEN`)
- Days are **America/Los_Angeles** calendar days.

## Running the scripts

The scripts require Bash, curl, and Python 3 on macOS or Linux. Use the bundled
wrapper for requests; it handles auth, URL-encoding, and error reporting.

Resolve script paths relative to the directory containing this installed
`SKILL.md`. Set `GAMETAPE_SKILL_DIR` to that absolute directory in each shell
session before running the examples below. It is a variable you set, not one
provided by the agent. Quote the path because installation paths can contain
spaces. Do not assume the current working directory is the skill directory.

```bash
GAMETAPE_SKILL_DIR="/absolute/path/to/the/installed/gametape"
bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" log                      # today's action log (Pacific)
bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" log 2026-07-20           # one day's action log
bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" chunks --date 2026-07-20 # per-minute timeline
bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" chunks --from 2026-07-20T17:00:00Z --to 2026-07-20T19:00:00Z
bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" chunk <uuid>             # full analysis for one chunk
bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" health                   # unauthenticated liveness check
```

Full endpoint spec, query params, response schemas, and error slugs are in
[reference.md](reference.md) — read it when you need field-level detail.

## How to answer questions efficiently

Work top-down; the data volume varies by ~1000x between layers:

1. **The day log first.** "What did I do yesterday / at 3pm?" is answered by
   `gt.sh log <date>` — one flat, chronological text log of the whole day's
   actions, with Pacific timestamps. Each line reads
   `HH:MM:SS[-HH:MM:SS]  [App > context] action`, verbatim on-screen/typed
   text follows on `|`-indented lines, and `(idle / away)` / `(not recording)`
   rows mark gaps.
2. **Chunk timeline for drill-down.** `gt.sh chunks --date <d>` returns
   lightweight rows (timestamps, event counts, one-line `summary`, no analysis
   blob). A full day can be ~1000+ rows; prefer a `--from/--to` window when the
   user names a time range, and pipe through `jq`/filters rather than dumping
   raw JSON into your context.
3. **Full chunks sparingly.** `gt.sh chunk <id>` includes the complete
   `analysis` blob and is large. Fetch a handful of specifically relevant
   chunks, never a whole day's worth.

If a request returns `401 unauthorized` or no token is configured, help the
user follow the setup flow below. An existing `GAMETAPE_TOKEN` environment
variable is sufficient; it does not also need a token file.

## Security

- The token is a long-lived credential with read **and upload** access to the
  user's account. Never print it, echo it, commit it, or send it anywhere
  other than the `Authorization` header to the Gametape base URL.
- Chunk analyses contain screen contents — treat responses as sensitive
  personal data. Don't forward them to external services.

## Setup

When the user asks to set up Gametape, mint a dedicated agent token via the
passwordless email flow. Users can ask "Set up the Gametape skill" in any
supported agent. Claude Code also accepts `/gametape setup`; Codex accepts
`$gametape setup`. If no token exists, offer to run this flow. The user needs
to provide their account email and the emailed code once.

1. Confirm the email address to use (their Gametape account email).
2. Request a login code:
   ```bash
   bash "$GAMETAPE_SKILL_DIR/scripts/setup.sh" request <email>
   ```
3. Ask the user for the 6-digit code that just landed in their inbox
   (in dev it's printed to the backend console instead).
4. Exchange it for a token — this registers a device named
   `coding-agent-<hostname>` and writes the token to
   `~/.config/gametape/token` with mode 0600, without printing it:
   ```bash
   bash "$GAMETAPE_SKILL_DIR/scripts/setup.sh" verify <email> <code>
   ```
   Codes are short-lived and single-use; if verification fails with
   `invalid_code`, restart from step 2.
5. Verify it works: `bash "$GAMETAPE_SKILL_DIR/scripts/gt.sh" log` should return
   JSON, not a 401.

Re-running setup for the same device rotates the token (the old one stops
working). The device shows up in the user's account like any other, so it can
be revoked independently of their recorder app.

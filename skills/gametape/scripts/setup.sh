#!/usr/bin/env bash
# Mint a Gametape agent token via the passwordless email flow.
#
#   setup.sh request <email>           # send a one-time code to the inbox
#   setup.sh verify  <email> <code>    # exchange the code for a token
#   setup.sh status                    # where the token lives + a liveness check
#
# The token is written to $GAMETAPE_TOKEN_FILE (default ~/.config/gametape/token)
# with mode 0600 and is never printed.
set -euo pipefail

BASE_URL="${GAMETAPE_BASE_URL:-https://gametape.morphik.ai}"
TOKEN_FILE="${GAMETAPE_TOKEN_FILE:-$HOME/.config/gametape/token}"

usage() {
  sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

# POST a JSON body built safely by python3; prints "HTTPSTATUS <status>" on the
# last line so callers can branch without curl -f eating the error body.
post_json() {
  local path="$1" body="$2"
  curl -sS -X POST "$BASE_URL$path" \
    -H 'Content-Type: application/json' \
    -d "$body" \
    -w '\nHTTPSTATUS %{http_code}\n'
}

json_body() {
  python3 - "$@" <<'PY'
import json, sys
pairs = sys.argv[1:]
print(json.dumps({pairs[i]: pairs[i + 1] for i in range(0, len(pairs), 2)}))
PY
}

cmd="${1:-}"
case "$cmd" in
  request)
    [ $# -eq 2 ] || usage
    email="$2"
    resp="$(post_json /api/v1/auth/request_code "$(json_body email "$email")")"
    status="$(printf '%s\n' "$resp" | awk '/^HTTPSTATUS /{print $2}')"
    if [ "$status" != "200" ]; then
      # An invalid address currently surfaces as a 404 (server quirk), not 422.
      echo "Request failed (HTTP $status) — check the email address." >&2
      exit 1
    fi
    echo "A 6-digit code was emailed to $email (valid ~10 minutes, single use)."
    ;;

  verify)
    [ $# -eq 3 ] || usage
    email="$2" code="$3"
    host="$(hostname -s | tr '[:upper:]' '[:lower:]')"
    body="$(json_body email "$email" code "$code" \
      device_id "coding-agent-$host" \
      device_name "Coding agent ($host)" \
      platform agent)"
    resp="$(post_json /api/v1/auth/verify "$body")"
    status="$(printf '%s\n' "$resp" | awk '/^HTTPSTATUS /{print $2}')"
    payload="$(printf '%s\n' "$resp" | sed '/^HTTPSTATUS /d')"

    if [ "$status" != "201" ]; then
      echo "Verification failed (HTTP $status): $payload" >&2
      exit 1
    fi

    mkdir -p "$(dirname "$TOKEN_FILE")"
    printf '%s' "$payload" | python3 -c '
import json, sys
print(json.load(sys.stdin)["token"], end="")
' >"$TOKEN_FILE.tmp"
    chmod 600 "$TOKEN_FILE.tmp"
    mv "$TOKEN_FILE.tmp" "$TOKEN_FILE"

    printf '%s' "$payload" | python3 -c '
import json, sys
r = json.load(sys.stdin)
print("Signed in as %s; device %r (%s)." % (r["user"]["email"], r["device"]["name"], r["device"]["hardware_id"]))
'
    echo "Token saved to $TOKEN_FILE (mode 0600, not printed)."
    ;;

  status)
    if [ -f "$TOKEN_FILE" ]; then
      echo "Token file: $TOKEN_FILE ($(stat -f '%Sp' "$TOKEN_FILE" 2>/dev/null || stat -c '%A' "$TOKEN_FILE"))"
    else
      echo "No token at $TOKEN_FILE — run: setup.sh request <email>, then setup.sh verify <email> <code>"
    fi
    curl -sS "$BASE_URL/api/v1/health" && echo
    ;;

  *) usage ;;
esac

#!/usr/bin/env bash
# Read-only Gametape API wrapper. Handles auth + URL-encoding.
#
#   gt.sh log [YYYY-MM-DD]                         # one day's flat DSL action log (default today)
#   gt.sh chunks [--date <YYYY-MM-DD>]             # timeline for a Pacific day (default today)
#   gt.sh chunks --from <ISO8601> --to <ISO8601>   # timeline for an explicit UTC window
#   gt.sh chunks ... [--limit <N>]                 # cap rows (default 1500, max 5000)
#   gt.sh chunk <uuid>                             # one chunk incl. full analysis blob (large)
#   gt.sh health                                   # unauthenticated liveness check
#
# Token: $GAMETAPE_TOKEN, else $GAMETAPE_TOKEN_FILE (default ~/.config/gametape/token).
set -euo pipefail

BASE_URL="${GAMETAPE_BASE_URL:-https://gametape.morphik.ai}"
TOKEN_FILE="${GAMETAPE_TOKEN_FILE:-$HOME/.config/gametape/token}"

usage() {
  sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
  exit 2
}

token() {
  if [ -n "${GAMETAPE_TOKEN:-}" ]; then
    printf '%s' "$GAMETAPE_TOKEN"
  elif [ -f "$TOKEN_FILE" ]; then
    tr -d '[:space:]' <"$TOKEN_FILE"
  else
    echo "No Gametape token found ($TOKEN_FILE). Ask your agent to set up the Gametape skill." >&2
    exit 1
  fi
}

urlencode() {
  python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$1"
}

# get <path> [key value]... — authenticated GET with encoded query params.
get() {
  local path="$1" query="" sep="?"
  shift
  while [ $# -gt 0 ]; do
    query="$query$sep$1=$(urlencode "$2")"
    sep="&"
    shift 2
  done
  local tok status body
  tok="$(token)"
  body="$(curl -sS -H "Authorization: Bearer $tok" \
    -w '\nHTTPSTATUS %{http_code}' "$BASE_URL/api/v1$path$query")"
  status="${body##*HTTPSTATUS }"
  body="$(printf '%s' "$body" | sed '$d')"
  printf '%s\n' "$body"
  case "$status" in
    2*) ;;
    401) echo "Unauthorized: token missing/revoked. Ask your agent to set up the Gametape skill." >&2; exit 1 ;;
    *) echo "HTTP $status" >&2; exit 1 ;;
  esac
}

cmd="${1:-}"
case "$cmd" in
  health)
    curl -sS "$BASE_URL/api/v1/health" && echo
    ;;

  log)
    case $# in
      1) get /log ;;
      2) get /log date "$2" ;;
      *) usage ;;
    esac
    ;;

  chunk)
    [ $# -eq 2 ] || usage
    get "/chunks/$(urlencode "$2")"
    ;;

  chunks)
    shift
    params=()
    while [ $# -gt 0 ]; do
      case "$1" in
        --date)  params+=(date "$2");  shift 2 ;;
        --from)  params+=(from "$2");  shift 2 ;;
        --to)    params+=(to "$2");    shift 2 ;;
        --limit) params+=(limit "$2"); shift 2 ;;
        *) usage ;;
      esac
    done
    get /chunks "${params[@]+"${params[@]}"}"
    ;;

  *) usage ;;
esac

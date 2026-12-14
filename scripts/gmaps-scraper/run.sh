#!/usr/bin/env bash
#
# Google Maps lead scraper wrapper for solis-network.
#
# Builds (once) and runs gosom/google-maps-scraper in CLI mode to collect
# business leads (name, phone, website, address, rating, ...) for one or more
# Google Maps search queries.
#
# Usage:
#   scripts/gmaps-scraper/run.sh "coffee shops in Boulder, Colorado"
#   scripts/gmaps-scraper/run.sh -f my-queries.txt
#
# Options:
#   -f FILE     Read one query per line from FILE (instead of a single query arg).
#   -o FILE     Output file path (default: scripts/gmaps-scraper/output/results.csv).
#   -j          Output JSON Lines instead of CSV.
#   -d N        Scroll depth / result batches (default: 1 — keep small for tests).
#   -e          Also extract emails from each business website (slower).
#   -h          Show this help.
#
# Notes:
#   * This scraper drives a headless Chromium via Playwright and fetches data
#     from Google Maps live. The cloud environment's network policy must allow
#     cdn.playwright.dev (one-time browser download) and Google's hosts, or the
#     run fails with a "request blocked" / 403 error. See README.md.
#   * First run clones + compiles the scraper into .cache/ (gitignored). This
#     needs the Go toolchain (go.mod pins Go 1.27.4; GOTOOLCHAIN=auto fetches it).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="$SCRIPT_DIR/.cache"
SRC_DIR="$CACHE_DIR/google-maps-scraper"
BIN="$SRC_DIR/google-maps-scraper"
OUT_DIR="$SCRIPT_DIR/output"
REPO_URL="https://github.com/gosom/google-maps-scraper.git"

QUERY_FILE=""
SINGLE_QUERY=""
OUT_FILE="$OUT_DIR/results.csv"
JSON=0
DEPTH=1
EMAIL=0

usage() { sed -n '2,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

while getopts ":f:o:jd:eh" opt; do
  case "$opt" in
    f) QUERY_FILE="$OPTARG" ;;
    o) OUT_FILE="$OPTARG" ;;
    j) JSON=1 ;;
    d) DEPTH="$OPTARG" ;;
    e) EMAIL=1 ;;
    h) usage 0 ;;
    *) echo "Unknown option: -$OPTARG" >&2; usage 1 ;;
  esac
done
shift $((OPTIND - 1))

if [[ -z "$QUERY_FILE" ]]; then
  if [[ $# -lt 1 || -z "${1:-}" ]]; then
    echo "Error: provide a query string or -f FILE." >&2
    usage 1
  fi
  SINGLE_QUERY="$1"
fi

# --- Build the scraper once (cached) --------------------------------------
if [[ ! -x "$BIN" ]]; then
  echo ">> Building google-maps-scraper (first run, cached in .cache/) ..."
  command -v go >/dev/null || { echo "Error: Go toolchain not found on PATH." >&2; exit 1; }
  mkdir -p "$CACHE_DIR"
  if [[ ! -d "$SRC_DIR/.git" ]]; then
    git clone --depth 1 "$REPO_URL" "$SRC_DIR"
  fi
  ( cd "$SRC_DIR" && GOTOOLCHAIN=auto go build -o google-maps-scraper . )
  echo ">> Build complete: $BIN"
fi

# --- Prepare input + output -----------------------------------------------
mkdir -p "$OUT_DIR"
TMP_QUERIES=""
if [[ -n "$QUERY_FILE" ]]; then
  [[ -f "$QUERY_FILE" ]] || { echo "Error: query file not found: $QUERY_FILE" >&2; exit 1; }
  INPUT="$QUERY_FILE"
else
  TMP_QUERIES="$(mktemp)"
  printf '%s\n' "$SINGLE_QUERY" > "$TMP_QUERIES"
  INPUT="$TMP_QUERIES"
fi
trap '[[ -n "$TMP_QUERIES" ]] && rm -f "$TMP_QUERIES"' EXIT

ARGS=(-input "$INPUT" -results "$OUT_FILE" -depth "$DEPTH" -c 1 -exit-on-inactivity 3m)
[[ "$JSON" -eq 1 ]] && ARGS+=(-json)
[[ "$EMAIL" -eq 1 ]] && ARGS+=(-email)

echo ">> Running: google-maps-scraper ${ARGS[*]}"
"$BIN" "${ARGS[@]}"
echo ">> Done. Results written to: $OUT_FILE"

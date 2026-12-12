#!/usr/bin/env bash
# Post a fixture to the TRMNL plugin's webhook and print the HTTP status.
# usage: scripts/preview.sh tests/payloads/today.json
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ $# -eq 1 ] && [ -f "$1" ] || { echo "usage: $0 <payload.json>" >&2; exit 2; }
TRMNL_WEBHOOK=$(sed -n 's/^TRMNL_WEBHOOK=//p' "$here/trmnl.env" | head -n1)
TRMNL_WEBHOOK=${TRMNL_WEBHOOK#\"}; TRMNL_WEBHOOK=${TRMNL_WEBHOOK%\"}
TRMNL_WEBHOOK=${TRMNL_WEBHOOK#\'}; TRMNL_WEBHOOK=${TRMNL_WEBHOOK%\'}
[ -n "$TRMNL_WEBHOOK" ] || { echo "TRMNL_WEBHOOK is empty in scripts/trmnl.env" >&2; exit 1; }
{ printf '{"merge_variables": '; cat "$1"; printf '}'; } |
  curl -s --max-time 30 -o /dev/null -w '%{http_code}\n' -X POST \
    -H 'Content-Type: application/json' --data-binary @- "$TRMNL_WEBHOOK"

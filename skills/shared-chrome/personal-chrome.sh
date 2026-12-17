#!/usr/bin/env bash
# Run a chrome-devtools CLI command in the user's PERSONAL Chrome (their own profile), e.g.
#   personal-chrome.sh list_pages
#   personal-chrome.sh new_page "https://example.com"
#   personal-chrome.sh stop
# Uses its own daemon (--sessionId) so the shared-Chrome daemon is left alone.
set -euo pipefail
SID=5e1f # "self"; session ids must be hex

if [ "${1:-}" != stop ] && ! chrome-devtools status --sessionId=$SID 2>/dev/null | grep -qi 'auto-\?connect'; then
  chrome-devtools start --sessionId=$SID --autoConnect >/dev/null
fi
exec chrome-devtools "$@" --sessionId=$SID

#!/usr/bin/env bash
# Ensure the shared Chrome (port 9223, profile ~/.config/chrome-mcp) is running, and that the
# chrome-devtools CLI daemon talks to it. Prints the Chrome version.
# Chrome is started via systemd-run so it outlives the agent command that launched it.
set -euo pipefail
PORT=9223
BROWSER_URL="http://127.0.0.1:$PORT"
ready() { curl -s --noproxy '*' -m 1 "$BROWSER_URL/json/version" | jq -er .Browser; }

ensure_chrome() {
  ready && return 0
  systemctl --user reset-failed chrome-mcp.service 2>/dev/null || true
  systemd-run --user --quiet --collect --unit=chrome-mcp \
    google-chrome-stable --remote-debugging-port=$PORT --user-data-dir="$HOME/.config/chrome-mcp" \
    --no-first-run --no-default-browser-check
  for _ in $(seq 100); do
    ready && return 0
    sleep 0.1
  done
  echo "Chrome did not open port $PORT; see: journalctl --user -u chrome-mcp" >&2
  return 1
}

# The CLI daemon starts on first use with default args, which attach to the user's personal Chrome.
ensure_cli_daemon() {
  command -v chrome-devtools >/dev/null || return 0
  chrome-devtools status 2>/dev/null | grep -q "$BROWSER_URL" && return 0
  chrome-devtools start --browserUrl="$BROWSER_URL" >/dev/null 2>&1
  chrome-devtools status 2>/dev/null | grep -q "$BROWSER_URL" || {
    echo "chrome-devtools daemon is not using $BROWSER_URL; check: chrome-devtools status" >&2
    return 1
  }
}

ensure_chrome
ensure_cli_daemon

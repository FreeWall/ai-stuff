---
name: shared-chrome
description: Pick and connect to the right Chrome for browser work through the chrome-devtools MCP or CLI. By default, the shared agent Chrome (port 9223, profile ~/.config/chrome-mcp); the user's personal Chrome only when they explicitly ask for it. Use before any chrome-devtools call, when a task needs sites the user is signed into, or when several chats drive the browser at once.
---

## 0. Which browser?

- **Default: the shared agent Chrome** (everything below from step 1 on).
- **Personal Chrome, only when the user explicitly asks for it**, e.g. "in my browser", "in my personal Chrome", "in my profile". Then skip steps 1-3 and follow "Personal Chrome" at the end. Don't use it just because a site needs a login; ask the user to sign in in the shared Chrome instead.
- Unsure which one they mean? Ask.

## Shared agent Chrome

One persistent Chrome is shared by all agents. The user's logins live in its profile, so never delete the profile, never start a second Chrome on the same profile, and never kill this Chrome unless asked.

- Port: `9223`. Port 9222 belongs to the user's personal Chrome. Don't use it, except as described under "Personal Chrome".
- Profile: `~/.config/chrome-mcp`.
- The chrome-devtools MCP must run with `--browser-url=http://127.0.0.1:9223`. If its tools show some other browser, or fail to connect, say so; don't fall back to another Chrome.
- No chrome-devtools MCP tools? Use the `chrome-devtools` CLI (`chrome-devtools-cli` skill). The script below also points the CLI daemon at this Chrome.
- If `list_pages` shows the user's own sites (calendar, dashboards, etc.), you're connected to their personal Chrome: stop, run the script again, and check again.

## 1. Make sure Chrome is running

Run this one command once, before the first chrome-devtools call, outside the sandbox (the sandbox has its own network and no display):

```bash
~/projects/ai-stuff/skills/shared-chrome/start-chrome.sh
```

It prints the Chrome version once Chrome is ready, and it's quick when Chrome already runs. It starts Chrome as the systemd user unit `chrome-mcp`, so Chrome outlives your command. Don't start Chrome any other way: a Chrome launched in your own shell, foreground or with `&`, gets killed when that command or chat ends. If the script fails, show its error to the user.

## 2. Work in your own tab

Other chats may be using the same browser at the same time.

- Open your own tab with `new_page`, and note its page id.
- Pass that `pageId` to every page tool. Never act on tabs you didn't open; they belong to other chats or to the user.
- Close your tab with `close_page` when done.

## 3. Logins

- If a site needs a login, ask the user to sign in in that Chrome window. Don't type their credentials.
- Logins persist across Chrome restarts. If the user closes the window, run the script from step 1 again.
- If Google blocks sign-in ("This browser or app may not be secure"), ask the user to close the shared Chrome, sign in once with `google-chrome-stable --user-data-dir=$HOME/.config/chrome-mcp`, close it again, and then run the script from step 1.

## Personal Chrome (only on explicit request)

The user's own Chrome, with their real accounts. The chrome-devtools MCP tools always point at the shared Chrome, so here use the CLI through this wrapper, outside the sandbox:

```bash
~/projects/ai-stuff/skills/shared-chrome/personal-chrome.sh list_pages
~/projects/ai-stuff/skills/shared-chrome/personal-chrome.sh new_page "https://example.com"
~/projects/ai-stuff/skills/shared-chrome/personal-chrome.sh take_snapshot <pageId>
```

It takes the same commands and arguments as `chrome-devtools` (see the `chrome-devtools-cli` skill), and it runs its own daemon, so shared-Chrome work in other chats isn't affected.

- **Tell the user first:** Chrome shows an "Allow remote debugging?" popup on the first connection, and they must click Allow.
- **Connection fails:** ask them to enable remote debugging at `chrome://inspect/#remote-debugging` in their Chrome. Never launch a Chrome with their profile yourself.
- **Don't mix them up:** don't run `start-chrome.sh` for personal work, and never use plain `chrome-devtools`, the MCP tools or `--browserUrl` for it.
- **Their tabs are theirs:** work in your own tab (`new_page`), never close or navigate tabs you didn't open, and don't submit forms, send messages or buy anything without explicit confirmation.
- **When done:** run `personal-chrome.sh stop` so the connection to their browser doesn't stay open.

# master-bar

One row above the Claude Code prompt box, in the terminal and in the Desktop app:

```
◑ ctx 48%  ◔ 5h 22%  ◕ 7d 71%  ♨ cache warm 42m  [Master prompt]
```

- **Rings**: context window fill, 5-hour and 7-day usage limits. Green below 70%, yellow below 90%, red past it. `–` means Claude Code has no reading yet (for example before the first reply, or when you're not on a subscription).
- **Cache**: `warm Nm` counts down an hour from the last main-conversation request; after that it says `cold`.
- **Master prompt**: rewrites the draft in your prompt box into a stronger, more ambitious prompt and puts it back in the box for you to read before sending. If you edit the draft while it works, it leaves your edit alone.

The bar only reads Claude Code's own figures. The model is called only when you press Master prompt, on the same model your session uses (Opus when the session hasn't sent a request yet). That call counts toward your usage.

## Install

Put this folder somewhere durable (for example `~/.claude/mods/master-bar`), then add it to the `env` block of `~/.claude/settings.json`, which the terminal and the Desktop app both read:

```json
{
  "env": { "CLAUDE_CODE_PLUGIN_DIRS": "~/.claude/mods/master-bar" }
}
```

Start a new session (terminal `claude`, or a new session in the Desktop app's Code tab). To try it in one terminal session only: `claude --plugin-dir ~/.claude/mods/master-bar`.

Check it with `claude plugin validate ~/.claude/mods/master-bar` and `claude plugin test ~/.claude/mods/master-bar`.

To change the cache lifetime, edit `CACHE_TTL_MS` in `hooks/register.tsx`.

## In the embermarch-first-build cloud environment

This copy lives in the repository and is switched on by `.claude/settings.json` (`"master-bar@embermarch": true`).
A cloud machine starts with no plugin sources registered, so the environment's setup script must run:

```bash
./scripts/claude-cloud-setup.sh
```

It registers this repository's `.claude-plugin/marketplace.json` in that machine's `~/.claude` and never edits the repository.
On a computer that already has another `master-bar` installed, Claude Code loads only one of them, so the bar never doubles.

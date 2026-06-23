# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A personal Claude Code configuration repo. Its main artifact is `statusline-command.sh`, a
bash status line that Claude Code renders at the bottom of the terminal. There is no build
system, package manager, or test suite — it's a single shell script plus its documentation
(`README-statusline.md`, written in Vietnamese).

## How the status line works

Claude Code invokes the command in `settings.json`'s `statusLine` block on every render and
**pipes a JSON blob to stdin**. The script reads it via `jq` (`input=$(cat)`), then prints two
lines:

- Line 1: `user@host`, the cwd (with `$HOME` collapsed to `~`, mimicking zsh `%~`), the git
  branch in `[brackets]` when inside a repo, the model name (`.model.display_name`, magenta),
  and the current thinking effort (`think:<level>` from `.effort.level`; shows `think:off` when
  `.thinking.enabled` is `false`).
- Line 2 (quota): context-window usage (`ctx`, from `.context_window.used_percentage`) plus
  5-hour and 7-day account rate-limit usage, read from `.rate_limits.five_hour` /
  `.rate_limits.seven_day` (`used_percentage` + `resets_at` unix timestamp; `ctx` has no reset
  countdown). Each shows a 10-cell `[██░░░░░░░░]` progress bar (rendered by `make_bar`, filled
  count = round to nearest) followed by the percentage. Color thresholds apply to both the
  percentage and the bar's filled cells: green `<50`, yellow `50–79`, red `≥80`. Segments are
  joined by a gray ` · ` separator (`$SEP`).

Quota data is server-side and account-wide (not counted locally), so it is consistent across
tabs/devices — but a given tab's numbers only update when *that tab* next calls the API.

## Testing a change

No Claude Code restart needed to test — feed the script a fake JSON payload on stdin:

```bash
echo '{
  "cwd": "'"$HOME"'/projects/demo",
  "rate_limits": {
    "five_hour": { "used_percentage": 7.0000001, "resets_at": '"$(( $(date +%s) + 16440 ))"' },
    "seven_day": { "used_percentage": 9, "resets_at": '"$(( $(date +%s) + 455760 ))"' }
  }
}' | bash statusline-command.sh; echo
```

To inspect the real payload Claude Code sends, temporarily add `echo "$input" >
/tmp/claude-statusline-input.json` right after `input=$(cat)`, trigger a render, then
`jq . /tmp/claude-statusline-input.json` (remove the debug line afterward). If there is no
`rate_limits` key, the installed Claude Code is too old.

## Installing on a machine

Copy `statusline-command.sh` to `~/.claude/` and point `~/.claude/settings.json` at it:

```json
{ "statusLine": { "type": "command", "command": "bash ~/.claude/statusline-command.sh" } }
```

## Portability constraints (do not break these)

The script must run on both macOS (system **bash 3.2**) and Linux (bash 4/5). When editing:

- Stick to bash 3.0+ syntax only — no associative arrays, no `${var^^}`, etc. The existing code
  uses `${var/#prefix/repl}`, `+=`, `local`, and `printf`.
- Prefer constructs identical on BSD and GNU (`date +%s`, `printf '%.2f'`, `git branch
  --show-current`). Avoid relying on `grep`/`sed` behavior that differs between the two.
- `settings.json` always calls the script via `bash`, so login-shell choice (zsh on macOS) is
  irrelevant.
- `jq` is a hard dependency; the script already detects its absence and prints an
  OS-appropriate install hint before exiting cleanly (`exit 0`).

## Customization points in the script

- Colors / thresholds: `pct_color` (ANSI `31`=red, `33`=yellow, `32`=green, `36`=cyan, `90`=gray).
- Decimal places: `pct_fmt` (`printf '%.2f'`).
- Progress bar width / glyphs: `make_bar` (2nd arg is width; `█`/`░` are the filled/empty cells).
- Other available JSON fields for extending line 1/2: `.model.display_name`,
  `.cost.total_cost_usd`, `.context_window.used_percentage`, `.version`, `.output_style.name`.

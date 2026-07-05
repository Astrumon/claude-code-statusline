# claude-code-statusline

Rich statusline for [Claude Code](https://claude.ai/code) with usage bars, session cost, git branch, and session time.

![preview](https://raw.githubusercontent.com/Astrumon/claude-code-statusline/main/preview.png)

## Features

- **Usage bars** — 5-hour and 7-day rate limits with progress bars and reset countdown
- **Context window** — visual bar with warning at 60% and critical alert at 90%
- **Session cost** — `$0.123` running total for the current session
- **Lines changed** — `+57 -15` added/removed lines this session
- **Git branch** — 🌿 color-coded by branch name hash
- **Worktree indicator** — shows `original → worktree` branch when active
- **Model + agent** — current model name, plus subagent name when running
- **Session time** — elapsed time color-coded: teal (<1h) → yellow (1–3h) → orange (>3h)

## Requirements

- `python3` in PATH (on Windows the script also falls back to the `py` launcher or `python` if the `python3`/`python` App Execution Aliases are Microsoft Store stubs)
- `git` in PATH

## Installation

### Windows (Git Bash)

```bash
cp statusline-windows.sh ~/.claude/statusline-command.sh
chmod +x ~/.claude/statusline-command.sh
```

### macOS

```bash
cp statusline-macos.sh ~/.claude/statusline-command.sh
chmod +x ~/.claude/statusline-command.sh
```

### Linux

```bash
cp statusline-linux.sh ~/.claude/statusline-command.sh
chmod +x ~/.claude/statusline-command.sh
```

### Configure Claude Code

Add to `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

## Preview

```
┌ Usage
│ ⏱  5h  █████████████░░░░░░░  65%  resets in 3h44m
│ 📆  7d  ████████████████░░░░  81%  resets in 1d10h
│ 🧠 Ctx  ██████░░░░░░░░░░░░░░  28% (72% left)
│ 💰 $0.920 │ +57 -15
│
│  🌿 feature/my-branch  │  🤖 Sonnet 4.6  │  ⏳ started 21:00 · 3h21m
└─────────────────────────────────────────────────────
```

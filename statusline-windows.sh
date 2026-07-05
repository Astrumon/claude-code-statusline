#!/bin/bash

# ── helpers ────────────────────────────────────────────────────────────────────
input=$(cat)

# ── pick a working Python interpreter ──────────────────────────────────────────
# On Windows the `python`/`python3` App Execution Aliases are Microsoft Store
# stubs that print "Python" and exit without running. Prefer a real interpreter.
if command -v python3 >/dev/null 2>&1 && python3 -c '' >/dev/null 2>&1; then
  PY=python3
elif command -v py >/dev/null 2>&1 && py -c '' >/dev/null 2>&1; then
  PY=py
elif command -v python >/dev/null 2>&1 && python -c '' >/dev/null 2>&1; then
  PY=python
else
  PY=python3
fi

# ANSI color palette
RESET="\033[0m"
BOLD="\033[1m"
DIM="\033[2m"

RED="\033[38;5;196m"
ORANGE="\033[38;5;208m"
YELLOW="\033[38;5;220m"
GREEN="\033[38;5;82m"
CYAN="\033[38;5;87m"
BLUE="\033[38;5;33m"
PURPLE="\033[38;5;135m"
MAGENTA="\033[38;5;201m"
PINK="\033[38;5;213m"
TEAL="\033[38;5;43m"

# ── parse JSON via "$PY" ─────────────────────────────────────────────────────
_jq() {
  local path="$1"
  local default="${2:-}"
  echo "$input" | "$PY" -c "
import sys, json
try:
    d = json.load(sys.stdin)
    keys = '$path'.lstrip('.').split('.')
    for k in keys:
        if d is None: break
        d = d.get(k) if isinstance(d, dict) else None
    val = d if d is not None else None
    if val is None:
        print('$default', end='')
    else:
        print(val, end='')
except Exception:
    print('$default', end='')
" 2>/dev/null
}

# ── branch color (hash-based, varied) ─────────────────────────────────────────
cwd=$(_jq .workspace.current_dir)
branch=$(git -C "$cwd" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")

BRANCH_COLORS=("$CYAN" "$PURPLE" "$PINK" "$TEAL" "$BLUE" "$MAGENTA" "$GREEN" "$YELLOW" "$ORANGE")
if [ -n "$branch" ]; then
  hash=$(echo "$branch" | cksum | awk '{print $1}')
  idx=$((hash % ${#BRANCH_COLORS[@]}))
  BRANCH_COLOR="${BRANCH_COLORS[$idx]}"
else
  BRANCH_COLOR="$CYAN"
fi

# ── progress bar builder ───────────────────────────────────────────────────────
build_bar() {
  local pct="$1"
  local width="$2"
  local fill_color="$3"
  local empty_color="$4"

  local filled=$("$PY" -c "import math; print(min(int(round(float('$pct') * $width / 100)), $width))" 2>/dev/null || echo 0)
  local empty=$(( width - filled ))

  printf "%b" "$fill_color"
  [ "$filled" -gt 0 ] && printf '%0.s█' $(seq 1 $filled)
  printf "%b" "$empty_color"
  [ "$empty" -gt 0 ] && printf '%0.s░' $(seq 1 $empty)
  printf "%b" "$RESET"
}

# ── rate limits (Row 1) ────────────────────────────────────────────────────────
five_pct=$(_jq .rate_limits.five_hour.used_percentage)
week_pct=$(_jq .rate_limits.seven_day.used_percentage)
five_reset=$(_jq .rate_limits.five_hour.resets_at)
week_reset=$(_jq .rate_limits.seven_day.resets_at)

row1=""

if [ -n "$five_pct" ] || [ -n "$week_pct" ]; then
  row1="${DIM}┌ ${RESET}${BOLD}Usage${RESET}\n"

  if [ -n "$five_pct" ]; then
    if   "$PY" -c "exit(0 if float('$five_pct') >= 90 else 1)"; then bar_col="$RED"
    elif "$PY" -c "exit(0 if float('$five_pct') >= 70 else 1)"; then bar_col="$ORANGE"
    elif "$PY" -c "exit(0 if float('$five_pct') >= 50 else 1)"; then bar_col="$YELLOW"
    else bar_col="$GREEN"; fi

    bar=$(build_bar "$five_pct" 20 "$bar_col" "$DIM")
    pct_str=$("$PY" -c "print(f'{float(\"$five_pct\"):3.0f}%')")

    reset_str=""
    if [ -n "$five_reset" ]; then
      now=$(date +%s)
      diff=$(( ${five_reset%.*} - now ))
      if [ "$diff" -gt 0 ]; then
        mins=$(( diff / 60 ))
        hrs=$(( mins / 60 ))
        mins=$(( mins % 60 ))
        reset_str="${DIM} resets in ${hrs}h${mins}m${RESET}"
      fi
    fi

    row1+="${DIM}│${RESET} ⏱  5h  ${bar} ${BOLD}${bar_col}${pct_str}${RESET}${reset_str}\n"
  fi

  if [ -n "$week_pct" ]; then
    if   "$PY" -c "exit(0 if float('$week_pct') >= 90 else 1)"; then bar_col="$RED"
    elif "$PY" -c "exit(0 if float('$week_pct') >= 70 else 1)"; then bar_col="$ORANGE"
    elif "$PY" -c "exit(0 if float('$week_pct') >= 50 else 1)"; then bar_col="$YELLOW"
    else bar_col="$GREEN"; fi

    bar=$(build_bar "$week_pct" 20 "$bar_col" "$DIM")
    pct_str=$("$PY" -c "print(f'{float(\"$week_pct\"):3.0f}%')")

    reset_str=""
    if [ -n "$week_reset" ]; then
      now=$(date +%s)
      diff=$(( ${week_reset%.*} - now ))
      if [ "$diff" -gt 0 ]; then
        days=$(( diff / 86400 ))
        hrs=$(( (diff % 86400) / 3600 ))
        reset_str="${DIM} resets in ${days}d${hrs}h${RESET}"
      fi
    fi

    row1+="${DIM}│${RESET} 📆  7d  ${bar} ${BOLD}${bar_col}${pct_str}${RESET}${reset_str}\n"
  fi
fi

# ── context usage (Row 2) ──────────────────────────────────────────────────────
ctx_used=$(_jq .context_window.used_percentage)

if [ -z "$ctx_used" ]; then
  total_tokens=$(_jq .context_window.total_input_tokens)
  window_size=$(_jq .context_window.context_window_size)
  if [ -n "$total_tokens" ] && [ -n "$window_size" ] && [ "$window_size" != "0" ]; then
    ctx_used=$("$PY" -c "print(f'{float(\"$total_tokens\") / float(\"$window_size\") * 100:.1f}')" 2>/dev/null)
  fi
fi

row2=""
if [ -n "$ctx_used" ]; then
  ctx_int=$("$PY" -c "print(int(round(float('$ctx_used'))))" 2>/dev/null || echo 0)
  ctx_rem=$(( 100 - ctx_int ))

  if   [ "$ctx_int" -ge 90 ]; then
    bar_col="$RED";    alert=" ${BOLD}${RED}⚠ CONTEXT CRITICAL${RESET}"
  elif [ "$ctx_int" -ge 60 ]; then
    bar_col="$ORANGE"; alert=" ${BOLD}${YELLOW}⚡ Context warning${RESET}"
  elif [ "$ctx_int" -ge 40 ]; then
    bar_col="$YELLOW"; alert=""
  else
    bar_col="$GREEN";  alert=""
  fi

  bar=$(build_bar "$ctx_used" 20 "$bar_col" "$DIM")
  pct_str=$("$PY" -c "print(f'{float(\"$ctx_used\"):3.0f}%')")

  row2="${DIM}│${RESET} 🧠 Ctx  ${bar} ${BOLD}${bar_col}${pct_str}${RESET} ${DIM}(${ctx_rem}% left)${RESET}${alert}\n"
fi

# ── session cost + diff (Row 2b) ──────────────────────────────────────────────
cost_usd=$(_jq .cost.total_cost_usd)
lines_added=$(_jq .cost.total_lines_added)
lines_removed=$(_jq .cost.total_lines_removed)

row2b=""
if [ -n "$cost_usd" ]; then
  cost_str=$("$PY" -c "print(f'\${float(\"$cost_usd\"):.3f}')" 2>/dev/null)

  diff_str=""
  if [ -n "$lines_added" ] || [ -n "$lines_removed" ]; then
    la="${lines_added:-0}"
    lr="${lines_removed:-0}"
    diff_str=" ${DIM}│${RESET} ${GREEN}+${la}${RESET} ${RED}-${lr}${RESET}"
  fi

  row2b="${DIM}│${RESET} 💰 ${BOLD}${YELLOW}${cost_str}${RESET}${diff_str}\n"
fi

# ── Row 3: branch + worktree + model + agent + session time ───────────────────
model_name=$(_jq .model.display_name "$(_jq .model.id unknown)")
agent_name=$(_jq .agent.name)
worktree_branch=$(_jq .worktree.branch)
transcript=$(_jq .transcript_path)
# normalize Windows backslashes to forward slashes (tr exit 1 is a harmless warning)
transcript=$(echo "$transcript" | tr '\\' '/' 2>/dev/null)

session_time=""
time_color="$TEAL"
if [ -n "$transcript" ]; then
  first_ts=$("$PY" -c "
import json, sys
path = '$transcript'
try:
    with open(path) as f:
        for line in f:
            obj = json.loads(line.strip())
            ts = obj.get('timestamp','')
            if ts:
                print(ts)
                break
except: pass
" 2>/dev/null)
  if [ -n "$first_ts" ]; then
    time_info=$("$PY" -c "
import datetime, sys
ts = '$first_ts'
try:
    ts_clean = ts.replace('Z', '+00:00')
    dt = datetime.datetime.fromisoformat(ts_clean)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=datetime.timezone.utc)
    epoch = int(dt.timestamp())
    local_dt = datetime.datetime.fromtimestamp(epoch)
    print(epoch, local_dt.strftime('%H:%M'))
except Exception:
    pass
" 2>/dev/null)
    first_epoch=$(echo "$time_info" | awk '{print $1}')
    start_time=$(echo "$time_info" | awk '{print $2}')
    if [ -n "$first_epoch" ] && [ -n "$start_time" ]; then
      now=$(date +%s)
      elapsed=$(( now - first_epoch ))
      e_h=$(( elapsed / 3600 ))
      e_m=$(( (elapsed % 3600) / 60 ))
      session_time=$(printf "started %s · %dh%02dm" "$start_time" "$e_h" "$e_m")
      if   [ "$e_h" -ge 3 ]; then time_color="$ORANGE"
      elif [ "$e_h" -ge 1 ]; then time_color="$YELLOW"
      else time_color="$TEAL"; fi
    fi
  fi
fi

if [ -n "$branch" ]; then
  branch_display="${BRANCH_COLOR}${BOLD} 🌿 $branch${RESET}"
else
  branch_display="${DIM}(no branch)${RESET}"
fi

worktree_display=""
if [ -n "$worktree_branch" ]; then
  orig_branch=$(_jq .worktree.original_branch)
  worktree_display=" ${DIM}[worktree: ${orig_branch} → ${worktree_branch}]${RESET}"
fi

if [ -n "$agent_name" ]; then
  model_display="${CYAN}${BOLD}🤖 ${model_name}${RESET} ${DIM}(${agent_name})${RESET}"
else
  model_display="${CYAN}${BOLD}🤖 ${model_name}${RESET}"
fi

time_display=""
[ -n "$session_time" ] && time_display=" ${DIM}│${RESET} ${time_color}⏳ ${session_time}${RESET}"

row3="${DIM}│${RESET} ${branch_display}${worktree_display}  ${DIM}│${RESET}  ${model_display}${time_display}\n"

# ── footer line ───────────────────────────────────────────────────────────────
row_footer="${DIM}└─────────────────────────────────────────────────────${RESET}"

# ── assemble ───────────────────────────────────────────────────────────────────
out=""
[ -n "$row1" ] && out+="$row1"
[ -n "$row2" ] && out+="$row2"
[ -n "$row2b" ] && out+="$row2b"
out+="${DIM}│${RESET}\n"
out+="$row3"
out+="$row_footer"

printf "%b" "$out"

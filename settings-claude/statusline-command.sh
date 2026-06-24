#!/bin/bash
input=$(cat)

# --- Dependency check: jq is required to parse the JSON input ---
if ! command -v jq >/dev/null 2>&1; then
    if [ "$(uname -s)" = "Darwin" ]; then          hint="brew install jq"
    elif command -v apt    >/dev/null 2>&1; then    hint="sudo apt install jq"
    elif command -v dnf    >/dev/null 2>&1; then    hint="sudo dnf install jq"
    elif command -v pacman >/dev/null 2>&1; then    hint="sudo pacman -S jq"
    elif command -v zypper >/dev/null 2>&1; then    hint="sudo zypper install jq"
    elif command -v yum    >/dev/null 2>&1; then    hint="sudo yum install jq"
    elif command -v apk    >/dev/null 2>&1; then    hint="sudo apk add jq"
    else                                            hint="cài jq: https://jqlang.github.io/jq/download/"
    fi
    printf '\033[31m⚠ statusline cần jq — chạy: \033[1m%s\033[0m' "$hint"
    exit 0
fi

cwd=$(echo "$input" | jq -r '.cwd')

# Replicate zsh %~ behavior: replace $HOME prefix with ~
display_dir="${cwd/#$HOME/~}"

user=$(whoami)
host=$(hostname -s)

# Get git branch safely without acquiring optional locks
branch=""
if git -C "$cwd" rev-parse --git-dir > /dev/null 2>&1; then
    # --show-current is portable (git >= 2.22) and avoids BSD/GNU grep/sed differences
    branch=$(git --no-optional-locks -C "$cwd" branch --show-current 2>/dev/null)
    [ -n "$branch" ] && branch=" [$branch]"
fi

# --- Quota line (5h + 7d rate limits) ---
now=$(date +%s)

# Color a percentage: green <50, yellow <80, red >=80 (rounds to int for compare)
pct_color() {
    local p; p=$(printf '%.0f' "$1")
    if   [ "$p" -ge 80 ]; then printf '\033[31m'   # red
    elif [ "$p" -ge 50 ]; then printf '\033[33m'   # yellow
    else printf '\033[32m'; fi                       # green
}

# Format a percentage to 2 decimals
pct_fmt() { printf '%.2f' "$1"; }

# Render a colored progress bar. Args: percentage, width (default 10).
# Filled part uses pct_color (green/yellow/red), empty part is gray.
make_bar() {
    local p=$1 width=${2:-10} pint filled empty i fill="" emp=""
    pint=$(printf '%.0f' "$p")
    [ "$pint" -lt 0 ]   && pint=0
    [ "$pint" -gt 100 ] && pint=100
    filled=$(( (pint * width + 50) / 100 ))   # round to nearest block
    empty=$(( width - filled ))
    for ((i=0; i<filled; i++)); do fill+="█"; done
    for ((i=0; i<empty;  i++)); do emp+="░";  done
    printf '%s%s\033[90m%s\033[0m' "$(pct_color "$p")" "$fill" "$emp"
}

# Human-friendly countdown until a unix timestamp
fmt_reset() {
    local target=$1 diff=$(( $1 - now ))
    [ "$diff" -lt 0 ] && diff=0
    local d=$(( diff / 86400 ))
    local h=$(( (diff % 86400) / 3600 ))
    local m=$(( (diff % 3600) / 60 ))
    if   [ "$d" -gt 0 ]; then printf '%dd%dh' "$d" "$h"
    elif [ "$h" -gt 0 ]; then printf '%dh%dm' "$h" "$m"
    else printf '%dm' "$m"; fi
}

SEP=$(printf '\033[90m  ·  \033[0m')

# Context-window usage (no reset countdown — it's not time-based)
# Always shown: defaults to 0 when Claude Code doesn't send the field.
ctx_pct=$(echo "$input" | jq -r '.context_window.used_percentage // 0')

quota=$(printf '\033[0mctx [%s\033[0m] %s%s%%\033[0m' \
    "$(make_bar "$ctx_pct" 10)" "$(pct_color "$ctx_pct")" "$(pct_fmt "$ctx_pct")")
if echo "$input" | jq -e '.rate_limits' > /dev/null 2>&1; then
    h5_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
    h5_rst=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
    d7_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
    d7_rst=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

    if [ -n "$h5_pct" ]; then
        [ -n "$quota" ] && quota+="$SEP"
        quota+=$(printf '\033[0m5h [%s\033[0m] %s%s%%\033[0m \033[90m(%s)\033[0m' \
            "$(make_bar "$h5_pct" 10)" "$(pct_color "$h5_pct")" "$(pct_fmt "$h5_pct")" "$(fmt_reset "$h5_rst")")
    fi
    if [ -n "$d7_pct" ]; then
        [ -n "$quota" ] && quota+="$SEP"
        quota+=$(printf '\033[0m7d [%s\033[0m] %s%s%%\033[0m \033[90m(%s)\033[0m' \
            "$(make_bar "$d7_pct" 10)" "$(pct_color "$d7_pct")" "$(pct_fmt "$d7_pct")" "$(fmt_reset "$d7_rst")")
    fi
fi

# --- Model name + current thinking effort (line 1 tail) ---
model_name=$(echo "$input" | jq -r '.model.display_name // empty')
think_on=$(echo "$input"   | jq -r '.thinking.enabled // false')
effort=$(echo "$input"     | jq -r '.effort.level // empty')

printf "\033[0m%s@%s \033[36m%s\033[0m\033[32m%s\033[0m" "$user" "$host" "$display_dir" "$branch"
[ -n "$model_name" ] && printf "%s\033[35m%s\033[0m" "$SEP" "$model_name"
if [ "$think_on" = "true" ]; then
    [ -n "$effort" ] && printf "\033[90m think:\033[0m\033[36m%s\033[0m" "$effort"
else
    printf "\033[90m think:off\033[0m"
fi
[ -n "$quota" ] && printf "\n%b" "$quota"

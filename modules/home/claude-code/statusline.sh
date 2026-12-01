# Claude Code status line: model, directory, session, subscription rate limits,
# context use and prompt-cache state. Claude Code passes session state as JSON
# on stdin; fields that are absent (non-subscribers, no named session, or
# before the first response) are omitted.
input=$(cat)

field() {
  jq -r "$1 // empty" <<<"$input"
}

model=$(field '.model.display_name')
effort=$(field '.effort.level')
dir=$(field '.workspace.current_dir // .cwd')
session=$(field '.session_name')
five_hour=$(field '.rate_limits.five_hour.used_percentage')
five_hour_reset=$(field '.rate_limits.five_hour.resets_at')
seven_day=$(field '.rate_limits.seven_day.used_percentage')
context=$(field '.context_window.used_percentage')
# jq's alternative operator treats false as empty, so read the boolean explicitly.
cache_warm=$(field 'if .prompt_cache.warm == null then empty else (.prompt_cache.warm | tostring) end')

# Colors use the terminal's 16-color palette so they follow the Ghostty theme.
reset='\033[0m'
dim='\033[2m'
blue='\033[34m'
yellow='\033[33m'

usage_color() {
  local percent=${1%.*}
  if [ "$percent" -ge 90 ]; then
    printf '\033[31m'
  elif [ "$percent" -ge 75 ]; then
    printf '%b' "$yellow"
  fi
}

# Time until an epoch-seconds reset, such as 2h10m or 35m. Empty once passed.
until_reset() {
  local remaining=$(("${1%.*}" - $(date +%s)))
  [ "$remaining" -gt 0 ] || return 0
  if [ "$remaining" -ge 3600 ]; then
    printf '%dh%02dm' $((remaining / 3600)) $((remaining % 3600 / 60))
  else
    printf '%dm' $((remaining / 60))
  fi
}

usage() {
  local label=$1 value=$2 suffix=${3:-}
  [ -n "$value" ] || return 0
  printf '%b%s %.0f%%%s%b' "$(usage_color "$value")" "$label" "$value" "$suffix" "$reset"
}

case "$dir" in
  "$HOME"*) dir="~${dir#"$HOME"}" ;;
esac

segments=()
if [ -n "$model" ]; then
  rendered=$(printf '%b%s%b' "$blue" "$model" "$reset")
  # Effort is absent for models that do not support it.
  [ -z "$effort" ] || rendered+=$(printf ' %b%s%b' "$dim" "$effort" "$reset")
  segments+=("$rendered")
fi
[ -z "$dir" ] || segments+=("$dir")
[ -z "$session" ] || segments+=("$(printf '%b%s%b' "$dim" "${session:0:30}" "$reset")")

reset_in=""
[ -z "$five_hour_reset" ] || reset_in=$(until_reset "$five_hour_reset")
rendered=$(usage 5h "$five_hour" "${reset_in:+ ↻$reset_in}")
[ -z "$rendered" ] || segments+=("$rendered")
for item in "7d:$seven_day" "ctx:$context"; do
  rendered=$(usage "${item%%:*}" "${item#*:}")
  [ -z "$rendered" ] || segments+=("$rendered")
done

case "$cache_warm" in
  true) segments+=("$(printf '%bcache warm%b' "$dim" "$reset")") ;;
  false) segments+=("$(printf '%bcache cold%b' "$yellow" "$reset")") ;;
esac

separator=$(printf '%b · %b' "$dim" "$reset")
output=""
for segment in "${segments[@]}"; do
  output+="${output:+$separator}$segment"
done
printf '%s\n' "$output"

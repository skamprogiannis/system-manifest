# Claude Code status line: model, directory, subscription rate limits and
# context use. Claude Code passes session state as JSON on stdin; windows that
# are absent (non-subscribers, or before the first response) are omitted.
input=$(cat)

field() {
  jq -r "$1 // empty" <<<"$input"
}

model=$(field '.model.display_name')
effort=$(field '.effort.level')
dir=$(field '.workspace.current_dir // .cwd')
five_hour=$(field '.rate_limits.five_hour.used_percentage')
seven_day=$(field '.rate_limits.seven_day.used_percentage')
context=$(field '.context_window.used_percentage')

# Colors use the terminal's 16-color palette so they follow the Ghostty theme.
reset='\033[0m'
dim='\033[2m'
blue='\033[34m'

usage_color() {
  local percent=${1%.*}
  if [ "$percent" -ge 90 ]; then
    printf '\033[31m'
  elif [ "$percent" -ge 75 ]; then
    printf '\033[33m'
  fi
}

usage() {
  local label=$1 value=$2
  [ -n "$value" ] || return 0
  printf '%b%s %.0f%%%b' "$(usage_color "$value")" "$label" "$value" "$reset"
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
for item in "5h:$five_hour" "7d:$seven_day" "ctx:$context"; do
  rendered=$(usage "${item%%:*}" "${item#*:}")
  [ -z "$rendered" ] || segments+=("$rendered")
done

separator=$(printf '%b · %b' "$dim" "$reset")
output=""
for segment in "${segments[@]}"; do
  output+="${output:+$separator}$segment"
done
printf '%s\n' "$output"

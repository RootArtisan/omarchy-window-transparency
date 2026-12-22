#!/usr/bin/env bash
# The more see-through the terminal, the clearer its text.
#   text-colors.sh PERCENT [THEME_DIR]   prints the escape sequences that set the theme's text colors for that
#   transparency: the theme's own at 0, then lighter and lighter (darker, on a light theme).
set -uo pipefail
percent="${1:-}"; theme="${2:-$HOME/.local/state/omarchy/current/theme}"
[[ $percent =~ ^[0-9]{1,3}$ ]] && ((10#$percent <= 100)) || { echo "The transparency is a number from 0 to 100." >&2; exit 2; }
[[ -r $theme/foot.ini ]] || exit 0
towards=255; grep -qE "^[[:space:]]*mode[[:space:]]*=[[:space:]]*[\"']light" "$theme/colors.toml" 2>/dev/null && towards=0
while IFS='=' read -r name color; do
  name=${name//[[:space:]]/}; color=${color//[[:space:]]/}; color=${color#\#}
  [[ $color =~ ^[0-9a-fA-F]{6}$ ]] || continue
  case $name in
    foreground) slot='10' ;;
    regular[1-7]) slot="4;${name#regular}" ;; # regular0 is the background's own shade
    bright[0-7]) slot="4;$((8 + ${name#bright}))" ;;
    *) continue ;;
  esac
  mixed=''
  for at in 0 2 4; do
    part=$((16#${color:at:2})) # at 100% the color goes 60% of the way, so red stays red
    mixed+=$(printf '%02x' $((part + (towards - part) * 10#$percent * 60 / 10000)))
  done
  printf '\033]%s;#%s\007' "$slot" "$mixed"
done <"$theme/foot.ini"

#!/usr/bin/env bash
# Transparency of the active window: 0 = solid, 100 = fully see-through.
#   transparency.sh --read             the active window: "foot", or "ADDRESS PERCENT LIMIT NAME" for any other app
#   transparency.sh --window N ADDR    the window ADDR at N, saving nothing (while dragging)
#   transparency.sh --keep N ADDR      the same, and keep N for that app: all its windows, now and later
#   transparency.sh --open [ADDR]      give a new window (or all of them) its app's kept value, or the default
# With the Hyprland plugin hypr-clear-text only the background of these windows fades, 0 to 100. Without it the
# whole window does, text included, so it stops at 50.
# Kept in ~/.local/state/window-transparency: "apps", and "default" (one number; no file = 0, solid).
# Foot is different: only its background changes, on every open terminal, the text gets clearer as it fades,
# and the value is kept.
#   transparency.sh --preview N   show N on the open windows, save nothing (while dragging)
#   transparency.sh --save N      the same, and keep it in foot.ini
#   transparency.sh --theme       after a theme change: take the theme's own value, if it has one, and repaint
# A theme suggests a value with a file named "terminal-transparency" holding one number.
set -uo pipefail
CONFIG="${TT_CONFIG:-$HOME/.config/foot/foot.ini}"
CURRENT="${TT_CURRENT:-$HOME/.local/state/omarchy/current}"

read_alpha() { sed -n 's/^[[:space:]]*alpha[[:space:]]*=[[:space:]]*\([0-9.]*\).*/\1/p' "$CONFIG" 2>/dev/null | tail -n 1; }
valid() { [[ $1 =~ ^[0-9]{1,3}$ ]] && ((10#$1 <= 100)); }
APPS="${TT_APPS:-$HOME/.local/state/window-transparency}"
# One writer at a time; the lock goes when the subshell that took it ends.
lock() { mkdir -p "$APPS" && exec 9>"$APPS/.lock" && flock -w 10 9; }
# The kept value of one app, written to a file of its own and moved into place.
write_app() ( # PERCENT CLASS
  lock || exit 1
  new=$(mktemp "$APPS/apps.XXXXXX") || exit 1
  trap 'rm -f "$new"' EXIT
  if [[ -f $APPS/apps ]]; then awk -F'\t' -v c="$2" '$2 != c' "$APPS/apps" >"$new" || exit 1; fi
  printf '%d\t%s\n' "$1" "$2" >>"$new" && mv -f "$new" "$APPS/apps"
)
write_alpha() (
  lock || exit 1
  new=$(awk -v t="$1" 'BEGIN { printf "%.2f", 1 - t / 100 }')
  [[ -f $CONFIG ]] || exit 0
  if [[ -z $(read_alpha) ]]; then
    printf '\n[colors-dark]\nalpha=%s\n' "$new" >>"$CONFIG"
  else
    sed -i --follow-symlinks "s/^[[:space:]]*alpha[[:space:]]*=.*/alpha=$new/" "$CONFIG" # sed writes a new file and moves it into place
  fi
)

clear=''; [[ $(hyprctl cleartext 0x0 2>/dev/null) == "no such window" ]] && clear=1
limit() { [[ -n $clear ]] && echo 100 || echo 50; }
windows() { hyprctl clients -j | jq -r '.[] | select(.class != "") | [.address, .pid, .class] | @tsv'; }
fade() { # ADDRESS PERCENT
  local value prop
  if [[ -n $clear ]]; then
    hyprctl cleartext "$1" "$2" >/dev/null
    # The landscape stays sharp behind the text, as it does behind a terminal.
    [[ $(hyprctl getprop "address:$1" no_blur) == true ]] || hyprctl dispatch "hl.dsp.window.set_prop({ window = \"address:$1\", prop = \"no_blur\", value = \"true\" })" >/dev/null
    # A whole-window fade from before the plugin was loaded would add up with this one.
    [[ $(hyprctl getprop "address:$1" opacity) =~ ^(1|0\.9) ]] && return
    value=1.00
  else
    value=$(awk -v t="$2" 'BEGIN { printf "%.2f", 1 - t / 100 }')
  fi
  for prop in opacity opacity_inactive; do
    hyprctl dispatch "hl.dsp.window.set_prop({ window = \"address:$1\", prop = \"$prop\", value = \"$value\" })" >/dev/null
  done
}
shown() {
  if [[ -n $clear ]]; then hyprctl cleartext "$1"; return; fi
  hyprctl getprop "address:$1" opacity | awk '{ printf "%d", (1 - $1) * 100 + 0.5 }'
}
wanted_for() { # CLASS
  local value
  value=$(awk -F'\t' -v c="$1" '$2 == c { print $1; exit }' "$APPS/apps" 2>/dev/null)
  [[ -n $value ]] || value=$(head -c 8 "$APPS/default" 2>/dev/null | tr -dc '0-9')
  valid "$value" || value=0
  ((10#$value <= $(limit))) || value=$(limit)
  echo "$((10#$value))"
}

case "${1:-}" in
  --read)
    IFS=$'\t' read -r address pid name < <(hyprctl activewindow -j | jq -r 'select(.address) | [.address, .pid, .class] | @tsv')
    [[ -n ${address:-} && $(cat "/proc/$pid/comm" 2>/dev/null) != foot ]] || { echo foot; exit 0; }
    printf '%s %s %s %s\n' "$address" "$(shown "$address")" "$(limit)" "$name"
    exit 0 ;;
  --window | --keep)
    valid "${2:-}" && ((10#$2 <= $(limit))) && [[ ${3:-} =~ ^0x[0-9a-f]+$ ]] || { echo "Use $1 with 0 to $(limit) and a window address." >&2; exit 2; }
    fade "$3" "$((10#$2))"
    [[ $1 == --keep ]] || exit 0
    class=$(windows | awk -F'\t' -v a="$3" '$1 == a { print $3 }')
    [[ -n $class ]] || exit 0
    write_app "$((10#$2))" "$class" || echo "The value for $class was not saved." >&2
    while IFS=$'\t' read -r address _ name; do [[ $name != "$class" || $address == "$3" ]] || fade "$address" "$((10#$2))"; done < <(windows)
    exit 0 ;;
  --open)
    while IFS=$'\t' read -r address pid name; do
      [[ -z ${2:-} || $address == "$2" ]] || continue
      [[ $(cat "/proc/$pid/comm" 2>/dev/null) != foot ]] || continue
      fade "$address" "$(wanted_for "$name")"
    done < <(windows)
    exit 0 ;;
  --preview | --save)
    valid "${2:-}" || { echo "The transparency is a number from 0 to 100." >&2; exit 2; }
    [[ $1 == --save ]] && write_alpha "$((10#$2))"
    opacity=$((100 - 10#$2)) ;;
  --theme)
    wanted=$(head -c 8 "$CURRENT/theme/terminal-transparency" 2>/dev/null | tr -dc '0-9')
    valid "$wanted" && write_alpha "$((10#$wanted))"
    alpha=$(read_alpha)
    [[ -n $alpha ]] || exit 0
    opacity=$(awk -v a="$alpha" 'BEGIN { printf "%d", a * 100 + 0.5 }') ;;
  *) echo "Use --read, --window N ADDRESS, --keep N ADDRESS, --open [ADDRESS], --preview N, --save N or --theme." >&2; exit 2 ;;
esac

background=$(omarchy-theme-color --file "$CURRENT/theme/colors.toml" background 2>/dev/null)
[[ $background =~ ^#[0-9a-fA-F]{6}$ ]] || exit 0
sequence=$(printf '\033]11;[%d]%s\007' "$opacity" "$background")
sequence+=$("$(dirname "${BASH_SOURCE[0]}")/text-colors.sh" "$((100 - opacity))" "$CURRENT/theme")
[[ -n ${TT_PRINT:-} ]] && { printf '%q\n' "$sequence"; exit 0; }
for pid in $(pgrep -u "$UID" -x foot); do
  # foot's own fdinfo names the terminal devices it drives
  for nr in $(sed -n 's/^tty-index:[[:space:]]*\([0-9]\+\).*/\1/p' "/proc/$pid/fdinfo/"* 2>/dev/null | sort -u); do
    { printf '%s' "$sequence" >"/dev/pts/$nr"; } 2>/dev/null || true
  done
done

# Window transparency

A slider in the Omarchy bar for the transparency of the window you are working in. It changes while you drag.

| Active window | What fades | Range | Kept |
|---|---|---|---|
| Foot terminal | only the background; the text gets lighter as it fades, so it stays easy to read (darker, on a light theme); all open terminals together | 0-100% | yes |
| any other app: browser, files, editor | the whole window, text included | 0-50% | yes, for each app |
| the same, with [Clear Text](https://github.com/RootArtisan/hypr-clear-text) loaded (experimental) | only the background; text and pictures stay solid | 0-100% | yes, for each app |

The icon beside the slider shows which of the two it is moving.

![The slider in the bar](slider.png)

## Install

```bash
omarchy plugin add https://github.com/RootArtisan/omarchy-window-transparency.git --enable
```

Tested on Omarchy 4.6.1 with Hyprland 0.57.2. It runs in the Omarchy bar, not in Hyprland: if it fails, the bar restarts and your windows stay open.

Nothing else to install: it uses `hyprctl`, `jq`, `awk`, `sed` and `flock`, which Omarchy already has.

## What it changes

- For Foot, one line in `~/.config/foot/foot.ini`: `alpha`. The text colours of open terminals are only changed on screen.
- For other apps, Hyprland's opacity of that one window. The value of each app is kept in `~/.local/state/window-transparency/apps`. To start every new window see-through, put a number in `~/.local/state/window-transparency/default`, for example 50.
- Nothing uses the network.
- Other terminals (Alacritty, Kitty, Ghostty) are treated like any other app: their text fades too.

## If something goes wrong

**The slider is not in the bar.** Run `omarchy plugin list`. If it is there but off: `omarchy plugin enable rootartisan.window-transparency`, then `omarchy restart shell`.

**The bar disappeared.** Press `Super + Return` for a terminal and run `omarchy restart shell`. If it does not come back: `omarchy plugin disable rootartisan.window-transparency`, then restart it again.

**A window is too faded to read.** Make it active and drag the slider to the left. To forget every kept value: `rm -r ~/.local/state/window-transparency`, then reopen your windows.

**The letters of an app fade too.** That is ordinary window opacity, which is why it stops at 50%. Our experimental plugin [Clear Text](https://github.com/RootArtisan/hypr-clear-text) keeps them solid; read its warnings before you install it.

**The terminal does not change.** Only Foot is supported this way. Open a new terminal; if it is still solid, look for `alpha` in `~/.config/foot/foot.ini`.

## Remove it

Drag the slider to 0 with a terminal active, then:

```bash
omarchy plugin remove rootartisan.window-transparency
rm -rf ~/.local/state/window-transparency
```

Windows that are already open turn solid when you reopen them.

## Report a bug

[Report a bug](https://github.com/RootArtisan/omarchy-window-transparency/issues/new?template=bug.yml) with the output of `omarchy version` and `hyprctl version`, and the name of the app.

## For theme authors

A theme can suggest a value: put a file named `terminal-transparency`, holding one number from 0 to 100 for the terminal, next to `colors.toml`. The plugin applies it when the theme is chosen.

Made for [Forest in the Mist](https://github.com/RootArtisan/omarchy-forest-in-the-mist-theme).

MIT License.

## Follow us

New themes and tools, in short films: [@root.artisan on Instagram](https://www.instagram.com/root.artisan/).

Guide and more tools: [rootartisan.com](https://rootartisan.com/window-transparency)

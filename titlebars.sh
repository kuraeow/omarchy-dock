#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
dir="$HOME/.config/hypr"
config="$dir/hyprland.lua"
module="$dir/kuraeow-titlebars.lua"
hook='require("hypr.kuraeow-titlebars")'
anchor='require("default.hypr.toggles")'
case ${1:-} in
  --check|--remove|--install) ;;
  *) echo "Usage: ./titlebars.sh --check|--install|--remove" >&2; exit 2 ;;
esac
if [[ $1 != --remove ]]; then
  stock=/usr/share/omarchy/default/hypr/workspace-modes.lua
  grep -Fq 'shape = "tile"' "$stock"
  grep -Fq 'hl.plugin.load(TITLEBARS)' "$stock"
  grep -Fxq "$anchor" "$config"
  [[ -f /usr/lib/omarchy-hyprland-titlebars/titlebars.so ]]
fi
if [[ $1 == --check ]]; then
  if grep -Fxq "$hook" "$config"; then cmp titlebars.lua "$module"; fi
  exit 0
fi
state="$HOME/.local/state/kuraeow.dock"
mkdir -p "$state"
backup=$(mktemp -d "$state/backup-titlebars-XXXXXXXX")
echo "Резервная копия — $backup"
cp -p "$config" "$backup/"
if [[ -f $module ]]; then cp -p "$module" "$backup/"; fi
rollback() {
  trap - ERR
  if [[ -f "$backup/kuraeow-titlebars.lua" ]]; then cp -p "$backup/kuraeow-titlebars.lua" "$module"; fi
  cp -p "$backup/hyprland.lua" "$config"
  if [[ ! -f "$backup/kuraeow-titlebars.lua" && -f "$module" ]] && cmp -s titlebars.lua "$module"; then mv "$module" "$backup/failed.lua"; fi
  hyprctl reload
  hyprctl configerrors
  exit 1
}
trap rollback ERR
if [[ $1 == --install ]]; then
  install -m 644 titlebars.lua "$module"
  awk -v hook="$hook" -v anchor="$anchor" '$0 == hook { next } $0 == anchor { print hook } { print }' "$config" > "$backup/new.lua"
else
  awk -v hook="$hook" '$0 != hook' "$config" > "$backup/new.lua"
fi
cp "$backup/new.lua" "$config"
hyprctl reload
sleep 0.4
errors=$(hyprctl configerrors)
if [[ -n "$errors" ]]; then echo "$errors" >&2; rollback; fi
if [[ $1 == --install ]]; then
  hyprctl getoption plugin:hyprbars:workspace_tag | grep -Eq '^str: *$'
elif [[ -f "$module" ]] && cmp -s titlebars.lua "$module"; then
  mv "$module" "$backup/removed.lua"
fi

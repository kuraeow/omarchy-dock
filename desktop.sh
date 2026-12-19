#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
bindings="$HOME/.config/hypr/bindings.lua"
module="$HOME/.config/hypr/kuraeow-desktop.lua"
hook='require("hypr.kuraeow-desktop")'
state="$HOME/.local/state/kuraeow.dock"
case ${1:-} in
  --check) grep -Fxq "$hook" "$bindings"; cmp desktop.lua "$module"; exit ;;
  --install|--remove) ;;
  *) echo "Usage: ./desktop.sh --install|--check|--remove" >&2; exit 2 ;;
esac
mkdir -p "$state"
backup=$(mktemp -d "$state/backup-desktop-XXXXXXXX")
echo "Резервная копия — $backup"
cp -p "$bindings" "$backup/"
if [[ -f "$module" ]]; then cp -p "$module" "$backup/"; fi
awk -v hook="$hook" '$0 != hook' "$bindings" > "$backup/new.lua"
if [[ $1 == --install ]]; then
  install -m644 desktop.lua "$module"
  echo "$hook" >> "$backup/new.lua"
fi
if ! cat "$backup/new.lua" > "$bindings" || ! hyprctl reload || ! errors=$(hyprctl configerrors) || [[ -n $errors ]]; then
  cat "$backup/bindings.lua" > "$bindings"
  if [[ -f "$backup/kuraeow-desktop.lua" ]]; then cp -p "$backup/kuraeow-desktop.lua" "$module"; fi
  hyprctl reload
  hyprctl configerrors
  echo "Не удалось подключить сочетания клавиш. ${errors:-}" >&2
  exit 1
fi
if [[ $1 == --remove && -f "$module" ]] && cmp -s desktop.lua "$module"; then mv "$module" "$backup/removed.lua"; fi

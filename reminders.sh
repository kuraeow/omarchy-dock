#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
id=kuraeow.reminders
stock=/usr/share/omarchy/shell/plugins/reminders
target="$HOME/.config/omarchy/plugins/$id"
lib="$HOME/.local/lib/$id"
service=kuraeow-reminders.service
units="$HOME/.config/systemd/user"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/$id"
jq -e 'select(.id=="omarchy.reminders" and .entryPoints.overlay=="ReminderFlow.qml") |
  .omarchy.clonedFrom=.id | .id="kuraeow.reminders" | .name="Persistent reminders" |
  .author="kuraeow" | .description="Set reminders by delay or local date and time"'   "$stock/manifest.json" > "$tmp/$id/manifest.json"
cp -R reminders/{ReminderFlow.qml,i18n} "$tmp/$id/"
python3 -c 'import ast; ast.parse(open("reminders/remind.py").read())'
for f in reminders/i18n/*.json; do jq -e . "$f" >/dev/null; done
case ${1:---check} in
  --check)
    if [[ -d "$target" ]]; then
      diff -qr "$tmp/$id" "$target"
      cmp reminders/remind.py "$lib/remind.py"
      cmp "reminders/$service" "$units/$service"
      systemctl --user is-enabled "$service"
    fi
    exit 0 ;;
  --install) ;;
  *) echo 'Usage: ./reminders.sh [--check|--install]' >&2; exit 2 ;;
esac
mkdir -p "$HOME/.local/state/$id" "$lib" "$units" "$(dirname "$target")"
backup=$(mktemp -d "$HOME/.local/state/$id/backup-XXXXXXXX")
echo "Резервная копия — $backup"
for f in "$HOME/.config/omarchy/shell.json" "$lib/remind.py" "$units/$service"; do
  if [[ -f "$f" ]]; then cp -p "$f" "$backup/"; fi
done
install -m 644 reminders/remind.py "$lib/"
install -m 644 "reminders/$service" "$units/"
systemctl --user daemon-reload
systemctl --user enable --now "$service"
if [[ -e "$target" ]]; then mv "$target" "$backup/"; fi
cp -R "$tmp/$id" "$target"
omarchy-shell shell rescanPlugins
for attempt in {1..50}; do
  if omarchy-plugin-list --json | jq -e --arg id "$id" 'any(.[]; .id == $id)' >/dev/null; then break; fi
  sleep 0.1
done
omarchy-plugin-enable "$id"
omarchy-plugin-list --json | jq -e --arg id "$id" 'any(.[]; .id==$id and .enabled) and any(.[]; .id=="omarchy.reminders" and (.enabled|not))'

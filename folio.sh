#!/usr/bin/env bash
# Folio's Pinned menu is compiled into the application, outside the dock.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
revision=e759cc99ce18edfa1c59a0c206d8f160019fb20c
target="$HOME/.local/bin/folio"
state="$HOME/.local/state/kuraeow.dock/folio"
owned() {
  [[ ! -L "$target" && -f "$state/installed.sha256" ]] &&
    sha256sum --check --status "$state/installed.sha256"
}
case ${1:-} in
  --remove)
    owned || { echo "Нет установленной копии или она изменена." >&2; exit 1; }
    "$here/folio-launchers.sh" --remove
    mv "$target" "$state/folio-$(date +%s%N)"
    exit 0 ;;
  --check) owned && cmp "$here/folio.patch" "$state/installed.patch" && "$here/folio-launchers.sh" --check; exit $? ;;
  --install) ;;
  *) echo 'Usage: ./folio.sh --install [source-dir] | --check | --remove' >&2; exit 2 ;;
esac
if [[ -e "$target" || -L "$target" ]] && ! owned; then
  echo "Не буду перезаписывать чужой файл $target." >&2
  exit 1
fi
if [[ -n ${2:-} ]]; then
  src=$(realpath "$2")
else
  src="${XDG_CACHE_HOME:-$HOME/.cache}/kuraeow.dock/folio-0.8.4"
  if [[ ! -d "$src/.git" ]]; then
    git clone --depth 1 --branch v0.8.4 https://github.com/omacom/folio.git "$src"
  fi
fi
cd "$src"
[[ $(git rev-parse HEAD) == "$revision" ]] || { echo "Нужен Folio 0.8.4" >&2; exit 1; }
if git diff --quiet HEAD && git apply --check "$here/folio.patch"; then
  git apply "$here/folio.patch"
fi
git diff HEAD | cmp - "$here/folio.patch"
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build -j"$(nproc --ignore=2)" --target folio test_places_disks
ctest --test-dir build -R '^test_places_disks$' --output-on-failure
mkdir -p "$(dirname "$target")" "$state"
tmp=$(mktemp "$target.XXXXXXXX")
install -m755 build/folio "$tmp"
mv -f "$tmp" "$target"
sha256sum "$target" > "$state/installed.sha256"
cp "$here/folio.patch" "$state/installed.patch"
 "$here/folio-launchers.sh" --install
echo "Folio установлен в $target. Откройте новое окно."

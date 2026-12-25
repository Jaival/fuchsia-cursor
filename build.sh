#!/bin/bash
# A script for preparing binaries of Fuchsia Cursors, created by Abdulkaiz Khatri.

set -euo pipefail

version="v2.0.1"

error() (
  set -o pipefail
  "$@" 2> >(sed $'s,.*,\e[31m&\e[m,' >&2)
)

get_config_file() {
  local key="${1}"
  local cfg_file="build.toml"

  if [[ $key == *"Right"* ]]; then
    cfg_file="build.right.toml"
  fi

  echo "$cfg_file"
}

with_version() {
  local comment="${1}"
  echo "$comment ($version)"
}

verify_x11() {
  local name="${1}"
  if [[ ! -f "themes/${name}/index.theme" ]] || [[ ! -d "themes/${name}/cursors" ]] || [[ -z "$(ls -A "themes/${name}/cursors")" ]]; then
    echo "Error: X11 cursor build failed for '${name}'." >&2
    exit 1
  fi
}

verify_win() {
  local name="${1}"
  if [[ ! -f "themes/${name}-Windows/install.inf" ]]; then
    echo "Error: Windows cursor build failed for '${name}'." >&2
    exit 1
  fi
}

if ! type -p ctgen >/dev/null; then
  error ctgen
  exit 127 # exit program with "command not found" error code
fi

declare -A names
names["Fuchsia"]=$(with_version "Fuchsia")
names["Fuchsia-Red"]=$(with_version "Fuchsia Red")
names["Fuchsia-Pop"]=$(with_version "Fuchsia Pop!")
names["Fuchsia-Amber"]=$(with_version "Fuchsia Yellowish")
names["Fuchsia-Dark"]=$(with_version "Fuchsia Dark")
names["Fuchsia-ThaiTea"]=$(with_version "Fuchsia ThaiTea")
names["Fuchsia-Blueberry"]=$(with_version "Fuchsia Blueberry")

# Cleanup old builds
rm -rf themes bin

# Building Fuchsia XCursor binaries
for key in "${!names[@]}"; do
  comment="${names[$key]}"
  cfg=$(get_config_file "$key")

  ctgen "configs/x.$cfg" -p x11 -d "bitmaps/$key" -n "$key" -c "$comment XCursors"
  verify_x11 "$key"
done

# Building Fuchsia Windows binaries
for key in "${!names[@]}"; do
  comment="${names[$key]}"
  cfg=$(get_config_file "$key")

  pids=()
  ctgen "configs/win_rg.$cfg" -d "bitmaps/$key" -n "$key-Regular" -c "$comment Regular Windows Cursors" &
  pids+=($!)
  ctgen "configs/win_lg.$cfg" -d "bitmaps/$key" -n "$key-Large" -c "$comment Large Windows Cursors" &
  pids+=($!)
  ctgen "configs/win_xl.$cfg" -d "bitmaps/$key" -n "$key-Extra-Large" -c "$comment Extra Large Windows Cursors" &
  pids+=($!)

  rc=0
  for pid in "${pids[@]}"; do
    wait "$pid" || rc=$?
  done
  (( rc == 0 )) || exit "$rc"

  verify_win "$key-Regular"
  verify_win "$key-Large"
  verify_win "$key-Extra-Large"
done

# Compressing Binaries
mkdir -p bin
cd themes

for key in "${!names[@]}"; do
  tar -cJvf "../bin/${key}.tar.xz" "${key}"
done

# Compressing fuchsia-all.tar.xz
cp ../LICENSE .
tar -cJvf "../bin/fuchsia-all.tar.xz" --exclude="*-Windows" .

# Compressing Fuchsia-*-Windows
for key in "${!names[@]}"; do
  zip -rv "../bin/${key}-Windows.zip" "${key}-Regular-Windows" "${key}-Large-Windows" "${key}-Extra-Large-Windows"
done

cd ..

# Copying License File for 'bitmaps'
cp LICENSE bitmaps/
zip -rv bin/bitmaps.zip bitmaps

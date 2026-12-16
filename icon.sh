#!/bin/bash
set -eu
dir=$(mktemp -d)
setdir="$dir/Mirror.iconset"
mkdir -p "$setdir"
swift -module-cache-path "$TMPDIR/MirrorModules" Icon.swift "$dir/master.png"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$dir/master.png" --out "$setdir/icon_${size}x${size}.png" >/dev/null
  sips -z "$((size*2))" "$((size*2))" "$dir/master.png" --out "$setdir/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$setdir" -o Mirror.icns
echo "$setdir"

#!/usr/bin/env bash
# Build the local Apple Silicon app (optionally with --dmg), or a universal app + dmg for CI.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
if [[ "$(xcode-select -p)" == /Library/Developer/CommandLineTools && -z "${SDKROOT:-}" && -d /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk ]]; then
  export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
fi
case "${1:-}" in
  ""|--dmg) arch=(--arch arm64)
      cargo build --locked --release -p evkey-core ;;
  --universal) arch=(--arch arm64 --arch x86_64)
      for triple in aarch64-apple-darwin x86_64-apple-darwin; do
        cargo build --locked --release -p evkey-core --target "$triple"
      done
      mkdir -p target/release
      lipo -create target/{aarch64,x86_64}-apple-darwin/release/libevkey_core.a -output target/release/libevkey_core.a ;;
  *) echo "Usage: $0 [--dmg | --universal]" >&2; exit 2 ;;
esac
swift build --package-path macos -c release "${arch[@]}" --product EVKey
bin="$(swift build --package-path macos -c release "${arch[@]}" --show-bin-path)"
name=Better-ViKey
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/$name.app"
mkdir -p build "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/EVKey" "$app/Contents/MacOS/$name"
cp macos/Info.plist "$app/Contents/"
cp crates/app/icons/icon.icns "$app/Contents/Resources/"
for res in "$bin"/*.bundle; do
  [[ ! -e "$res" ]] || cp -R "$res" "$app/Contents/Resources/"
done
plutil -lint "$app/Contents/Info.plist"
xattr -cr "$app"
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$app"
codesign --verify --deep --strict "$app"
rm -rf "build/$name.app"
ditto --noextattr "$app" "build/$name.app"
codesign --verify --deep --strict "build/$name.app"
echo "Built $root/build/$name.app"
if [[ "${1:-}" == --universal || "${1:-}" == --dmg ]]; then
  mkdir "$work/stage"
  cp -R "$app" "$work/stage/"
  ln -s /Applications "$work/stage/Applications"
  version="$(plutil -extract CFBundleShortVersionString raw macos/Info.plist)"
  if [[ "${1:-}" == --universal ]]; then
    dmg_suffix="universal"
  else
    dmg_suffix="arm64"
  fi
  hdiutil create -quiet -volname "$name" -srcfolder "$work/stage" -ov -format UDZO "build/$name-$version-$dmg_suffix.dmg"
fi

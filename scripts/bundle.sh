#!/bin/zsh
# Build Halo.app (release), ad-hoc sign it, and optionally install to ~/Applications.
#   scripts/bundle.sh            build into ./build/Halo.app
#   scripts/bundle.sh --install  also copy to ~/Applications and relaunch
set -euo pipefail
cd "$(dirname "$0")/.."

arch_flags=()
if [[ "${1:-}" == "--universal" ]]; then arch_flags=(--arch arm64 --arch x86_64); fi
swift build -c release "${arch_flags[@]}"
scripts/icon.zsh
BIN="$(swift build -c release "${arch_flags[@]}" --show-bin-path)/Halo"
APP="build/Halo.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/DefaultExtensions"
cp "$BIN" "$APP/Contents/MacOS/Halo"
cp build/Halo.icns "$APP/Contents/Resources/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Extensions/*.json "$APP/Contents/Resources/DefaultExtensions/"
codesign --force --deep --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x Halo 2>/dev/null || true
  rm -rf "$HOME/Applications/Halo.app"
  mkdir -p "$HOME/Applications"
  cp -R "$APP" "$HOME/Applications/Halo.app"
  open "$HOME/Applications/Halo.app"
  echo "Installed and launched ~/Applications/Halo.app"
fi

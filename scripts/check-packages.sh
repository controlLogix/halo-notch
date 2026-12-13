#!/usr/bin/env bash
set -euo pipefail
root="$RUNNER_TEMP/audit"
extractor="$PWD/Desktop/node_modules/.bin/asar"
cd "$root/input"
sha256sum -c SHA256SUMS
# Existing releases can gain an installer without replacing their original checksums.
if [[ -f Halo-Windows-x64-Setup.exe.sha256 ]]; then
  sha256sum -c Halo-Windows-x64-Setup.exe.sha256
fi
# Refuse accidental packaging of user-specific profiles or sign-in files.
{ unzip -Z1 Halo-Windows-x64.zip; unzip -Z1 Halo-macOS-universal.zip; tar -tzf Halo-Linux-x64.tar.gz; } > "$root/entries"
if grep -Eiq '(^|/)(auth\.json|credentials\.json|api-token|workspace\.json|clipboard\.json|\.env(\..*)?|\.claude|\.codex|\.grok|[^/]*\.(key|p12|pem))(/|$)' "$root/entries"; then
  echo "Unexpected profile data in release file list"
  exit 1
fi
unzip -q Halo-Windows-x64.zip '*/resources/app.asar'
tar -xzf Halo-Linux-x64.tar.gz Halo-linux-x64/resources/app.asar
unzip -q Halo-macOS-universal.zip 'Halo.app/Contents/*'
cp -R Halo.app/Contents/Resources "$root/released/mac"
diff --strip-trailing-cr -qr "$root/source/Extensions" "$root/released/mac/DefaultExtensions"
for platform in win32 linux; do
  dest="$root/released/$platform"
  "$extractor" extract "Halo-$platform-x64/resources/app.asar" "$dest"
  diff --strip-trailing-cr -qr "$root/source/Desktop/src" "$dest/src"
  diff --strip-trailing-cr -qr "$root/source/Extensions" "$dest/assets/Extensions"
  diff --strip-trailing-cr -q "$root/source/Desktop/main.cjs" "$dest/main.cjs"
  diff --strip-trailing-cr -q "$root/source/Desktop/preload.cjs" "$dest/preload.cjs"
  cmp "$root/source/Resources/Brand/Ribbon.png" "$dest/assets/Ribbon.png"
done
if find "$root/released" -iname '.env*' -o -iname '*credentials*' -o -iname 'api-token' -o -iname 'workspace.json' -o -iname 'auth.json' -o -iname '*.pem' -o -iname '*.key' | grep -q .; then
  echo 'Unexpected credential or profile file in packaged resources'
  exit 1
fi
"$RUNNER_TEMP/gitleaks" dir "$root/released" --redact=100

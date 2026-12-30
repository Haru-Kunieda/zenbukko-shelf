#!/bin/zsh
set -eu
cd "${0:A:h}"
name='Zenbukko Shelf'
mkdir -p build
target="$PWD/build/$name.app"
stage=$(mktemp -d "$PWD/build/.zenbukko-shelf.XXXXXXXX")
trap '[[ -z "${stage:-}" ]] || rm -rf -- "$stage"' EXIT
mkdir -p "$stage/Contents/MacOS" "$stage/Contents/Resources"
cat > "$stage/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>ja</string>
<key>CFBundleExecutable</key><string>ZenbukkoShelf</string>
<key>CFBundleIdentifier</key><string>local.zenbukko.shelf</string>
<key>CFBundleName</key><string>Zenbukko Shelf</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.4.0</string>
<key>CFBundleVersion</key><string>4</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>CFBundleIconFile</key><string>Shelf.icns</string>
</dict></plist>
PLIST
/usr/bin/arch -arm64 /usr/bin/swiftc -swift-version 5 -target arm64-apple-macos14.0 main.swift -o "$stage/Contents/MacOS/ZenbukkoShelf"
"$stage/Contents/MacOS/ZenbukkoShelf" --self-test
if [[ -f Shelf.icns ]]; then cp Shelf.icns "$stage/Contents/Resources/"; fi
/usr/bin/codesign --force --sign - "$stage" >/dev/null 2>&1
/usr/bin/codesign --verify "$stage"
if [[ -e "$target" ]]; then
  echo "Move the existing app out of build first." >&2; exit 5
fi
mv "$stage" "$target"
stage=''
printf 'Installed %s\n' "$target"

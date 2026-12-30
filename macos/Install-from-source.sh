#!/bin/zsh
set -euo pipefail
umask 077
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin:$PATH"
repo="${0:A:h:h}"
mode="${1:-}"
[[ "$(uname -m)" == arm64 ]] || { echo "Apple Silicon搭載Macが必要です。"; exit 1; }
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "AppleのCommand Line Toolsが必要です。ターミナルで xcode-select --install を実行し、Appleのインストールを完了してから、この手順を再実行してください。"
  exit 1
fi
if [[ "$mode" != '--no-open' ]] && pgrep -x ZenbukkoShelf >/dev/null 2>&1; then
  echo "Zenbukko Shelfを閉じてから再実行してください。"
  exit 1
fi
work="$(mktemp -d "${TMPDIR:-/tmp}/zenbukko-source-build.XXXXXXXX")"
echo "作業フォルダ: $work"
mkdir -p "$work/app-source" "$work/installer"
cp "$repo/main.swift" "$repo/build.sh" "$repo/Shelf.icns" "$work/app-source/"
for f in Setup.command Start.command Login.command backend-source.zip WHISPER-LICENSE pdf-rasterize.py ndlocr-lite pdftoppm ocr-constraints.txt; do
  cp "$repo/macos/$f" "$work/installer/"
done
echo "1/3 SwiftUIアプリをこのMacでビルド"
(cd "$work/app-source" && /bin/zsh build.sh)
/usr/bin/codesign --verify --deep --strict "$work/app-source/build/Zenbukko Shelf.app"
/usr/bin/ditto --norsrc --noextattr --noacl -c -k --keepParent "$work/app-source/build/Zenbukko Shelf.app" "$work/installer/ZenbukkoShelf.app.zip"
echo "2/3 WhisperをこのMacでビルド"
# Reuse an already-working locally installed backend only when Setup will preserve it.
existing="$HOME/.local/share/zenbukko"
if [[ -f "$existing/dist/index.js" && ! -f "$existing/.shelf-managed-install" ]]; then
  # Setup's existing-install branch does not execute or copy this placeholder.
  printf 'Existing backend; no Whisper install needed.\n' > "$work/installer/whisper-cli"
else
  uvarchive="$work/uv.tar.gz"
  /usr/bin/curl --fail --location --retry 2 --connect-timeout 15 --output "$uvarchive" 'https://github.com/astral-sh/uv/releases/download/0.8.12/uv-aarch64-apple-darwin.tar.gz'
  [[ "$(shasum -a 256 "$uvarchive" | awk '{print $1}')" == a3f78d20465c6d18f7072f118ce1c61b164b98698fdc37357e72958c7d1b68fd ]] || { echo "uvのチェックサム不一致"; exit 1; }
  /usr/bin/tar -xzf "$uvarchive" -C "$work"
  uv="$work/uv-aarch64-apple-darwin/uv"
  export UV_PYTHON_INSTALL_DIR="$work/python"
  export UV_CACHE_DIR="$work/uv-cache"
  "$uv" venv --python 3.11.11 "$work/venv"
  "$uv" pip install --python "$work/venv/bin/python" cmake==4.5.1
  git init -q "$work/whisper"
  git -C "$work/whisper" remote add origin https://github.com/ggml-org/whisper.cpp.git
  git -C "$work/whisper" fetch --depth=1 origin 080bbbe85230f624f0b52127f1ae1218247989f9
  git -C "$work/whisper" checkout --detach FETCH_HEAD
  [[ "$(git -C "$work/whisper" rev-parse HEAD)" == 080bbbe85230f624f0b52127f1ae1218247989f9 ]] || exit 1
  cm="$work/venv/bin/cmake"
  "$cm" -S "$work/whisper" -B "$work/whisper-build" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DBUILD_SHARED_LIBS=OFF -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON \
    -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF
  "$cm" --build "$work/whisper-build" --config Release --target whisper-cli -j 4
  cp "$work/whisper-build/bin/whisper-cli" "$work/installer/whisper-cli"
  "$work/installer/whisper-cli" --help >/dev/null 2>&1
fi
echo "3/3 セットアップ"
# The script and the locally compiled program preserve normal macOS security policies.
/bin/zsh "$work/installer/Setup.command" "${mode:-}"
echo "完了。作業フォルダは、必要に応じてFinderから削除できます: $work"

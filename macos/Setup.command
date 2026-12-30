#!/bin/zsh
set -euo pipefail
umask 077
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin:$PATH"
here="${0:A:h}"
root="$HOME/.local/share/zenbukko"
doc="$HOME/Documents/Zenbukko"
apps="$HOME/Applications"
mode="${1:-}"
fail(){ print -u2 "セットアップを中止しました: $*"; exit 1; }
say(){ print "\n$*"; }
[[ "$(uname -m)" == arm64 ]] || fail "Apple Silicon搭載Macが必要です。"
major="$(sw_vers -productVersion | cut -d. -f1)"
(( major >= 14 )) || fail "macOS 14以降が必要です。"
for f in backend-source.zip ZenbukkoShelf.app.zip whisper-cli WHISPER-LICENSE pdf-rasterize.py; do [[ -f "$here/$f" ]] || fail "$f がありません。ZIP全体を展開してください。"; done
# Do not overwrite an existing non-Shelf backend or its contents.
managed="$root/.shelf-managed-install"
if [[ -e "$root" && ! -f "$managed" && ! -f "$root/dist/index.js" ]]; then
  fail "既存のZenbukkoフォルダが見つかりました。上書きしません。既存環境を確認してください。"
fi
mkdir -p "$root" "$doc" "$apps"
if [[ ! -f "$root/dist/index.js" && ! -f "$managed" ]]; then touch "$managed"; fi
if [[ -f "$managed" ]]; then
  tools="$root/.tools/shelf-install"; cache="$tools/downloads"
  mkdir -p "$cache" "$tools"
  download(){ local url="$1" expected="$2" dest="$3" actual
    if [[ -f "$dest" ]]; then actual="$(shasum -a 256 "$dest" | awk '{print $1}')"; [[ "$actual" == "$expected" ]] && return; fail "チェックサム不一致: ${dest:t}"; fi
    /usr/bin/curl --fail --location --retry 2 --connect-timeout 15 --output "$dest.part" "$url"
    actual="$(shasum -a 256 "$dest.part" | awk '{print $1}')"
    [[ "$actual" == "$expected" ]] || fail "チェックサム不一致: ${dest:t}"
    mv "$dest.part" "$dest"
  }
  say "1/5 Node.js と uv を準備"
  node_dir="$tools/node-v24.14.0-darwin-arm64"
  if [[ ! -x "$node_dir/bin/node" ]]; then
    download "https://nodejs.org/dist/v24.14.0/node-v24.14.0-darwin-arm64.tar.gz" a1a54f46a750d2523d628d924aab61758a51c9dad3e0238beb14141be9615dd3 "$cache/node.tar.gz"
    /usr/bin/tar -xzf "$cache/node.tar.gz" -C "$tools"
  fi
  uvdir="$tools/uv-aarch64-apple-darwin"
  if [[ ! -x "$uvdir/uv" ]]; then
    download "https://github.com/astral-sh/uv/releases/download/0.8.12/uv-aarch64-apple-darwin.tar.gz" a3f78d20465c6d18f7072f118ce1c61b164b98698fdc37357e72958c7d1b68fd "$cache/uv.tar.gz"
    /usr/bin/tar -xzf "$cache/uv.tar.gz" -C "$tools"
  fi
  export PATH="$node_dir/bin:$PATH"
  export PUPPETEER_SKIP_DOWNLOAD=true
  say "2/5 Zenbukko を準備"
  if [[ ! -f "$root/package.json" ]]; then /usr/bin/ditto -x -k "$here/backend-source.zip" "$root"; fi
  cd "$root"
  if [[ ! -f dist/index.js || ! -d node_modules || ! -d web-ui/dist ]]; then
    "$node_dir/bin/npm" ci --no-audit --no-fund
    "$node_dir/bin/npm" --prefix web-ui ci --no-audit --no-fund
    "$node_dir/bin/npm" run build
  fi
  say "3/5 文字起こしを準備"
  mkdir -p "$root/whisper.cpp/build-cpu/bin"
  install -m 755 "$here/whisper-cli" "$root/whisper.cpp/build-cpu/bin/whisper-cli"
  cp "$here/WHISPER-LICENSE" "$root/whisper.cpp/LICENSE"
  "$root/whisper.cpp/build-cpu/bin/whisper-cli" --help >/dev/null 2>&1
  say "4/5 日本語OCRを準備"
  export UV_PYTHON_INSTALL_DIR="$tools/python"
  export UV_CACHE_DIR="$tools/uv-cache"
  venv="$root/.tools/ocr"
  if [[ ! -x "$venv/bin/ndlocr-lite" ]]; then
    ndl="$tools/ndlocr-lite-7c50c338a5324edfb3e441e7b2310878f5e0b494"
    if [[ ! -f "$ndl/pyproject.toml" ]]; then
      download "https://codeload.github.com/ndl-lab/ndlocr-lite/zip/7c50c338a5324edfb3e441e7b2310878f5e0b494" 454123f2a02aa5e973e175ab468fca73ba63206b2c6c950eee4a178cb3bf8a46 "$cache/ndlocr.zip"
      /usr/bin/ditto -x -k "$cache/ndlocr.zip" "$tools"
    fi
    "$uvdir/uv" venv --python 3.11.11 "$venv"
    "$uvdir/uv" pip install --python "$venv/bin/python" --constraint "$here/ocr-constraints.txt" "$ndl" imageio-ffmpeg==0.6.0
  fi
  mkdir -p "$root/.tools/ocr-bin"
  cp "$here/pdf-rasterize.py" "$root/.tools/ocr-bin/"
  cp "$here/ndlocr-lite" "$here/pdftoppm" "$root/.tools/ocr-bin/"
  chmod 755 "$root/.tools/ocr-bin/ndlocr-lite" "$root/.tools/ocr-bin/pdftoppm"
  ff="$("$venv/bin/python" -c 'import imageio_ffmpeg; print(imageio_ffmpeg.get_ffmpeg_exe())')"
  [[ -x "$ff" ]] || fail "FFmpegが見つかりません。"
  if [[ ! -e "$root/.tools/ocr-bin/ffmpeg" ]]; then ln -s "$ff" "$root/.tools/ocr-bin/ffmpeg"; fi
  export PATH="$root/.tools/ocr-bin:$PATH"
  export ZENBUKKO_NDLOCR_CMD="$root/.tools/ocr-bin/ndlocr-lite"
  say "5/5 Whisperモデルをダウンロード（約1.6GB）"
  "$node_dir/bin/node" --input-type=module -e "import {downloadWhisperModel} from './dist/whisper/models.js'; await downloadWhisperModel('large-v3-turbo')"
  "$node_dir/bin/node" dist/index.js doctor --model large-v3-turbo --json
  [[ -e "$doc/Zenbukkoを開く.command" ]] || { cp "$here/Start.command" "$doc/Zenbukkoを開く.command"; chmod 755 "$doc/Zenbukkoを開く.command"; }
  [[ -e "$doc/初回ログイン.command" ]] || { cp "$here/Login.command" "$doc/初回ログイン.command"; chmod 755 "$doc/初回ログイン.command"; }
else
  say "既存のZenbukko環境を検出しました。教材・ログイン状態・環境設定は変更しません。"
  [[ -f "$doc/Zenbukkoを開く.command" ]] || { cp "$here/Start.command" "$doc/Zenbukkoを開く.command"; chmod 755 "$doc/Zenbukkoを開く.command"; }
  [[ -f "$doc/初回ログイン.command" ]] || { cp "$here/Login.command" "$doc/初回ログイン.command"; chmod 755 "$doc/初回ログイン.command"; }
fi
say "アプリをインストール"
target="$apps/Zenbukko Shelf.app"
stage="$(mktemp -d "$apps/.zenbukko-install.XXXXXX")"
/usr/bin/ditto -x -k "$here/ZenbukkoShelf.app.zip" "$stage"
new="$stage/Zenbukko Shelf.app"
[[ -d "$new" ]] || fail "アプリの展開に失敗しました。"
/usr/bin/codesign --verify --deep --strict "$new"
# Do not replace a different app with the same name.
if [[ -e "$target" ]]; then
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$target/Contents/Info.plist" 2>/dev/null)" == local.zenbukko.shelf ]] || fail "同名の別アプリが存在します。"
  backup="$apps/Zenbukko Shelf backup $(date +%Y%m%d-%H%M%S).app"
  mv "$target" "$backup"
  if ! mv "$new" "$target"; then mv "$backup" "$target"; fail "アプリを配置できませんでした。"; fi
else
  mv "$new" "$target"
fi
rmdir "$stage"
say "セットアップ完了。アプリケーション（ユーザーのホーム内）から Zenbukko Shelf を開けます。"
say "初回ログインはアプリの設定から「ZEN Studyにログイン」へ進んでください。"
[[ "$mode" == '--no-open' ]] || open "$target"

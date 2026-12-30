#!/bin/zsh
set -eu
umask 077
root="$HOME/.local/share/zenbukko"
export PATH="$root/.tools/shelf-install/node-v24.14.0-darwin-arm64/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
cd "$root"
echo '公式のZEN Studyログイン画面に、自分で入力してください。ログイン後、このターミナルに戻ってReturnを押してください。'
node dist/index.js auth
echo 'ログイン情報はこのMac内に保存されました。本棚へ戻ってください。'

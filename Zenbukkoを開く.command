#!/bin/zsh
set -eu
umask 077
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
cd "$HOME/.local/share/zenbukko"
export PATH="$PWD/.tools/ocr-bin:$PATH"
api_pid=''; web_pid=''
cleanup() {
  [ -z "$web_pid" ] || kill "$web_pid" 2>/dev/null || true
  [ -z "$api_pid" ] || kill "$api_pid" 2>/dev/null || true
  [ -z "$web_pid" ] || wait "$web_pid" 2>/dev/null || true
  [ -z "$api_pid" ] || wait "$api_pid" 2>/dev/null || true
}
if lsof -nP -iTCP:8787 -sTCP:LISTEN >/dev/null 2>&1 || lsof -nP -iTCP:8788 -sTCP:LISTEN >/dev/null 2>&1; then
  echo '8787または8788番ポートは使用中です。Zenbukkoを既に開いている場合は http://127.0.0.1:8787/ にアクセスしてください。'
  exit 1
fi
trap cleanup EXIT
trap 'exit 0' INT TERM HUP
node dist/index.js api --host 127.0.0.1 --port 8788 & api_pid=$!
node dist/index.js web --host 127.0.0.1 --port 8787 --api-url http://127.0.0.1:8788 & web_pid=$!
for step in {1..30}; do
  kill -0 "$web_pid" 2>/dev/null && kill -0 "$api_pid" 2>/dev/null || exit 1
  if curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8787/ >/dev/null 2>&1 && curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8788/healthz >/dev/null 2>&1; then
    echo 'Zenbukko: http://127.0.0.1:8787/ (このMacのみ。停止は Control+C)'
    if [[ ! -f data/session.json ]]; then echo '初回は「初回ログイン.command」を開き、公式画面でログインしてください。'; fi
    if [[ "${1:-}" != --no-open ]]; then open 'http://127.0.0.1:8787/'; fi
    wait "$web_pid"
    exit
  fi
  sleep .3
done
echo '起動を確認できませんでした。'
exit 1

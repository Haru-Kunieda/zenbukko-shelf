#!/bin/zsh
set -eu
umask 077
root="$HOME/.local/share/zenbukko"
export PATH="$root/.tools/shelf-install/node-v24.14.0-darwin-arm64/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
cd "$root"
export PATH="$root/.tools/ocr-bin:$PATH"
api_pid=''; web_pid=''
cleanup(){
  [[ -z "$web_pid" ]] || kill "$web_pid" 2>/dev/null || true
  [[ -z "$api_pid" ]] || kill "$api_pid" 2>/dev/null || true
}
if lsof -nP -iTCP:8787 -sTCP:LISTEN >/dev/null 2>&1 || lsof -nP -iTCP:8788 -sTCP:LISTEN >/dev/null 2>&1; then
  echo 'すでにZenbukkoが起動しているか、ポートが使用中です。'
  exit 1
fi
trap cleanup EXIT
trap 'exit 0' INT TERM HUP
node dist/index.js api --host 127.0.0.1 --port 8788 & api_pid=$!
node dist/index.js web --host 127.0.0.1 --port 8787 --api-url http://127.0.0.1:8788 & web_pid=$!
for step in {1..50}; do
  kill -0 "$web_pid" 2>/dev/null && kill -0 "$api_pid" 2>/dev/null || exit 1
  if curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8787/ >/dev/null 2>&1 && curl --noproxy '*' -fsS --max-time 1 http://127.0.0.1:8788/healthz >/dev/null 2>&1; then
    echo 'Zenbukkoが起動しました（このMac内のみ）。'
    [[ "${1:-}" == --no-open ]] || open 'http://127.0.0.1:8787/'
    wait "$web_pid"
    exit
  fi
  sleep .3
done
exit 1

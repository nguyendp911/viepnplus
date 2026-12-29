#!/bin/bash
# Needs Linux with Swift, PHP and an empty MySQL database: DB=name DBUSER=user DBPASS=pass DBHOST=127.0.0.1:3306 Server/tests/run.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
work=$(mktemp -d); site="$work/family"; cp -r Server/family "$site"
port=${PORT:-8791}
PHP_CLI_SERVER_WORKERS=6 php -d post_max_size=8M -S 127.0.0.1:$port -t "$work" >"$work/php.log" 2>&1 & php=$!
trap 'kill $php; rm -rf "$work"' EXIT
sleep 1
curl -fsS -o "$work/installed.html" --data-urlencode "name=$DB" --data-urlencode "user=$DBUSER" --data-urlencode "pass=$DBPASS" --data-urlencode "host=$DBHOST" "http://127.0.0.1:$port/family/cai-dat.php"
OWNER=$(php -r 'echo (include $argv[1])["owner"];' "$site/config.php"); export OWNER SERVER="http://127.0.0.1:$port/family/"
grep -q "Cài đặt xong" "$work/installed.html"
! grep -q "$OWNER" "$work/installed.html"
test ! -e "$site/cai-dat.php"
# A newer version unpacked over the old one keeps the settings and clears the setup page away again.
cp Server/family/cai-dat.php "$site/"; before=$(md5sum < "$site/config.php")
curl -fsS "http://127.0.0.1:$port/family/index.php?a=hello" | grep -q '"ok":true'
test ! -e "$site/cai-dat.php"; test "$before" = "$(md5sum < "$site/config.php")"
for f in GroupLogic GroupWire GroupSync KinGraph StoryLogic; do cp App/$f.swift Server/tests/Sources/e2e/; done
cp Shared/Day.swift Shared/LunarDay.swift Server/tests/Sources/e2e/
[ -s Shared/Viet.json ] || python3 Tests/generate.py
swift build --package-path Server/tests 2>&1 | grep -E "error|warning: var|Compiling|Complete" | tail -30
Server/tests/.build/debug/e2e || { grep -iE "PHP|error" "$work/php.log" | tail; exit 1; }
if grep -E "PHP (Warning|Fatal|Notice)" "$work/php.log"; then exit 1; fi
test -z "$(find "$site/kho" -type f -path '*/*/*/*' | head -1)" || echo "note: files of the open group remain"

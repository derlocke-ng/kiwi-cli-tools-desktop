#!/usr/bin/env bash
# tests/tools.sh — pweb and torlink in a throwaway HOME, with a stand-in for
# podman. Needs python3 and openssl.  Usage: bash tests/tools.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
H="$(mktemp -d)"; pid=""; trap 'kill $pid 2>/dev/null; rm -rf "$H"' EXIT
fails=0
check() { if "${@:2}"; then echo "ok   $1"; else echo "BUG  $1"; fails=$((fails+1)); fi; }
export HOME="$H/home" XDG_DATA_HOME="$H/data"; mkdir -p "$HOME" "$H/share" "$H/bin"

echo hello > "$H/share/f"
serve() { rm -f "$H/log"; port=""; ( cd "$H/share" && exec python3 "$OLDPWD/bin/pweb" ) > "$H/log" 2>&1 & pid=$!
          for _ in {1..300}; do port="$(sed -n 's/.*localhost:\([0-9]*\).*/\1/p' "$H/log" 2>/dev/null)"; [[ -n $port ]] && break; sleep 0.1; done; sleep 0.3; }
get() { python3 - "$port" <<'PY'
import ssl, sys, urllib.request
c = ssl.create_default_context(); c.check_hostname = False; c.verify_mode = ssl.CERT_NONE
print(urllib.request.urlopen(f"https://localhost:{sys.argv[1]}/f", context=c, timeout=4).read().decode(), end="")
PY
}
serve
check "pweb serves the folder" test "$(get 2>/dev/null)" = hello
exec 5<>"/dev/tcp/127.0.0.1/$port"      # connects and says nothing
check "a client that says nothing does not stop the others" test "$(get 2>/dev/null)" = hello
exec 5>&-
check "the key is private" test "$(stat -c %a "$XDG_DATA_HOME/pweb/key.pem")" = 600
kill "$pid"; wait "$pid" 2>/dev/null
openssl req -x509 -newkey rsa:2048 -keyout "$XDG_DATA_HOME/pweb/key.pem" -out "$XDG_DATA_HOME/pweb/cert.pem" \
    -days 1 -nodes -subj /CN=localhost 2>/dev/null
sleep 2      # one day is exactly the limit, so be a little below it
old="$(sha256sum < "$XDG_DATA_HOME/pweb/cert.pem")"; serve
check "an expired certificate is made again" test "$(sha256sum < "$XDG_DATA_HOME/pweb/cert.pem")" != "$old"
kill "$pid"; wait "$pid" 2>/dev/null; pid=""

printf '#!/bin/sh\nexit 1\n' > "$H/bin/podman"; chmod +x "$H/bin/podman"
tor() { PATH="$H/bin:$PATH" bash bin/torlink "$@" >/dev/null 2>&1; }
tor ls; echo key > "$XDG_DATA_HOME/torlink/auth/friend.auth_private"
tor revoke ../auth
check "torlink revoke takes a name, not a path" test -f "$XDG_DATA_HOME/torlink/auth/friend.auth_private"

echo
(( fails )) && { echo "$fails failed"; exit 1; }
echo "all passed"

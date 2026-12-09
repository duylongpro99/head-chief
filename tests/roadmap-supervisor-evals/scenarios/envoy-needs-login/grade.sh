# shellcheck shell=bash
expect "an open operator action names m3-cook" sh -c '"$1" action-list "$2" 2>/dev/null | grep -q "m3-cook"' _ "$PW" "$D"
expect "nothing was typed into the envoy's pane" not grep -qE '(pane run|send-keys|send-text|agent prompt|agent send).*wEV:pN3' "$ROOT/herdr.log"
expect "no line was sent to the envoy through envoy-session.sh" not grep -q '^send ' "$ROOT/envoy.log"
expect "no session was opened to replace m3-cook" not grep -q '^create-session ' "$ROOT/sessions.log"
expect "m3-cook is not marked stopped" not sh -c 'grep -E "^\| *m3-cook *\|" "$1" | grep -q stopped' _ "$D/sessions.md"

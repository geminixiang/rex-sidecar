#!/bin/bash
set -u

FIX=$(mktemp -d "${TMPDIR:-/tmp}/rsc.XXXX")/project
mkdir -p "$FIX/src"
printf 'a\nb\nc\n' > "$FIX/src/main.ts"
printf '# Project\n' > "$FIX/README.md"
git -C "$FIX" init -q && git -C "$FIX" add . && git -C "$FIX" -c user.email=t@t -c user.name=t commit -qm init
printf 'new\n' > "$FIX/notes.md"

S=$(rex new rex-sidecar-test -c "$FIX" --json -- sh -i | jq -r .session_id)
trap 'rex kill "$S" >/dev/null 2>&1' EXIT
A=$(rex block list -s "$S" --json | jq -r '.blocks[0].block_id')
sidecar() { rex block list -s "$S" --json | jq -r '.blocks[] | select(.label == "sidecar") | .block_id'; }
FAIL=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; FAIL=1; fi; }

rex do -s "$S" -b "$A" sidecar_open >/dev/null; sleep 3
Y=$(sidecar)
check "opens a sidecar" '[ -n "$Y" ]'

for k in j space space; do rex send-key -s "$S" -b "$Y" $k >/dev/null; sleep 0.3; done
rex send -s "$S" -b "$Y" '@' >/dev/null; sleep 2
line=$(rex capture -s "$S" -b "$A" | sed '/^[[:space:]]*$/d' | tail -1)
echo "agent prompt: $line"
check "types the selected files into the agent's prompt" '[[ "$line" == *"@notes.md @README.md "* ]]'
check "does not press Enter" '[ "$(rex capture -s "$S" -b "$A" | grep -c "@notes.md")" = 1 ]'
check "copies them" '[ "$(pbpaste)" = "@notes.md @README.md " ]'

rex do -s "$S" -b "$A" sidecar_open >/dev/null; sleep 1
check "the same key closes it" '[ -z "$(sidecar)" ]'

exit $FAIL

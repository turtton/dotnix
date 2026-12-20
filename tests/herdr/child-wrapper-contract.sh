#!/usr/bin/env bash
set -euo pipefail

child=$(readlink -f "$1")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export OPENCODE_PORT=44568
export HOME="$work/home"
export FAKE_OC_LOG="$work/argv"

printf '#!%s\n' "$(command -v bash)" >"$work/opencode"
cat >>"$work/opencode" <<'STUB'
printf '%s\0' "$#" "$@" >"$FAKE_OC_LOG"
STUB
chmod +x "$work/opencode"

check_args() {
	mkdir -p "$HOME"
	printf '%s\0' "$#" "$@" >"$work/expected"
	bash "$child" "$work" "$work/opencode" "$@"
	cmp "$work/expected" "$FAKE_OC_LOG"
}

unset HERDR_SESSION HERDR_PANE_ID
check_args
check_args --version
check_args --server http://localhost:44568
check_args serve --port 4444
check_args run "a prompt with spaces" -- --port

export HERDR_SESSION=t HERDR_PANE_ID=1
sed -E 's|@[a-z-]+quota-script@|/dev/null|g; s|@quota-script@|/dev/null|g' "$child" >"$work/child"
child="$work/child"
check_args
check_args --prompt "a prompt with spaces"

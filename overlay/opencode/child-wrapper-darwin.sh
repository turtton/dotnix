#!/usr/bin/env bash

set -u

project_dir=$1
shift
opencode_bin=$1
shift

poller_pids=()

cleanup() {
	local pid
	for pid in "${poller_pids[@]}"; do
		kill "$pid" 2>/dev/null || true
		wait "$pid" 2>/dev/null || true
	done
	rm -rf "$HOME"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [[ -n ${HERDR_SESSION:-} && -n ${HERDR_PANE_ID:-} ]]; then
	if [[ -n ${GH_TOKEN:-} ]] || gh auth status >/dev/null 2>&1; then
		bash "@quota-script@" &
		poller_pids+=("$!")
	fi
	bash "@openai-quota-script@" &
	poller_pids+=("$!")
	bash "@crof-quota-script@" &
	poller_pids+=("$!")
	bash "@openrouter-quota-script@" &
	poller_pids+=("$!")
	bash "@kimi-quota-script@" &
	poller_pids+=("$!")
fi

cd "$project_dir"
"$opencode_bin" "$@"
exit_code=$?
exit "$exit_code"

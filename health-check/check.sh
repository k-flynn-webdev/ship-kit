#!/usr/bin/env bash
# Waits, then checks each container once. It fails when a container is missing, not running,
# not healthy, or has restarted. A container with no healthcheck fails: "running" proves
# too little. It does not print
# container logs, because they can hold personal data. The restart count is for containers that this deploy made new.
set -euo pipefail

: "${CONTAINERS:?Give at least one container name.}"
WAIT=${WAIT:-120}

say() {
    echo "$1"
    if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "$1" >> "$GITHUB_STEP_SUMMARY"; fi
}

read -r -a names <<< "$(tr '\n' ' ' <<< "$CONTAINERS")"
[ "${#names[@]}" -gt 0 ] || { echo "Give at least one container name."; exit 1; }

echo "Waiting ${WAIT}s before the check."
sleep "$WAIT"

format='{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}} {{.RestartCount}}'
failed=0
for name in "${names[@]}"; do
    if ! state=$(docker inspect --format "$format" "$name"); then
        say "🔴 $name: not found."
        failed=1
        continue
    fi
    read -r status health restarts <<< "$state"
    if [ "$status" = "running" ] && [ "$health" = "healthy" ] && [ "$restarts" = "0" ]; then
        say "🟢 $name: healthy."
    else
        say "🔴 $name: status=$status health=$health restarts=$restarts"
        failed=1
    fi
done
exit "$failed"

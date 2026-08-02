#!/usr/bin/env bash
set -Eeuo pipefail

OPTIONS_FILE=/data/options.json
LOG_LEVEL=info
RUNTIME_ROOT=/tmp/stream-server-runtime
CLEANUP_FLAG=/tmp/stream-server-cleanup.request
SERVER_PID=""
CONTROL_PID=""

if [[ -f "${OPTIONS_FILE}" ]]; then
  LOG_LEVEL="$(jq -r '.log_level // "info"' "${OPTIONS_FILE}")"
fi

case "${LOG_LEVEL}" in
  trace|debug|info|warn|error) ;;
  *) LOG_LEVEL=info ;;
esac

export HOME="${RUNTIME_ROOT}/home"
export XDG_CONFIG_HOME="${RUNTIME_ROOT}/config"
export XDG_CACHE_HOME="${RUNTIME_ROOT}/cache"
export XDG_DATA_HOME="${RUNTIME_ROOT}/data"
export TMPDIR="${RUNTIME_ROOT}/tmp"
export CLEANUP_FLAG
export RUST_LOG="server=${LOG_LEVEL},stream_server=${LOG_LEVEL},enginefs=${LOG_LEVEL}"

prepare_runtime() {
  rm -rf "${RUNTIME_ROOT}"
  mkdir -p \
    "${HOME}" \
    "${XDG_CONFIG_HOME}" \
    "${XDG_CACHE_HOME}" \
    "${XDG_DATA_HOME}" \
    "${TMPDIR}"
}

start_server() {
  echo "Starting stream server on port 11470 (log level: ${LOG_LEVEL})"
  /usr/local/bin/stream-server --no-tray &
  SERVER_PID=$!
}

stop_server() {
  if [[ -n "${SERVER_PID}" ]] && kill -0 "${SERVER_PID}" 2>/dev/null; then
    kill -TERM "${SERVER_PID}" 2>/dev/null || true
    for _ in $(seq 1 20); do
      if ! kill -0 "${SERVER_PID}" 2>/dev/null; then
        break
      fi
      sleep 0.25
    done
    if kill -0 "${SERVER_PID}" 2>/dev/null; then
      kill -KILL "${SERVER_PID}" 2>/dev/null || true
    fi
    wait "${SERVER_PID}" 2>/dev/null || true
  fi
  SERVER_PID=""
}

clear_playback_cache() {
  echo "Playback ended; clearing ephemeral stream data"
  stop_server
  prepare_runtime
  start_server
}

shutdown() {
  trap - TERM INT EXIT
  if [[ -n "${CONTROL_PID}" ]] && kill -0 "${CONTROL_PID}" 2>/dev/null; then
    kill -TERM "${CONTROL_PID}" 2>/dev/null || true
    wait "${CONTROL_PID}" 2>/dev/null || true
  fi
  stop_server
  rm -rf "${RUNTIME_ROOT}" "${CLEANUP_FLAG}"
}
trap shutdown TERM INT EXIT

# Versions before 0.4.0 used HOME=/data. Preserve only Home Assistant's options
# file and remove every legacy cache, database and generated server-state path.
find /data -mindepth 1 -maxdepth 1 ! -name options.json -exec rm -rf -- {} +
rm -f "${CLEANUP_FLAG}"
prepare_runtime

python3 /control.py &
CONTROL_PID=$!
start_server

while true; do
  if ! kill -0 "${CONTROL_PID}" 2>/dev/null; then
    echo "Cleanup control API exited unexpectedly"
    exit 1
  fi

  if [[ -f "${CLEANUP_FLAG}" ]]; then
    rm -f "${CLEANUP_FLAG}"
    clear_playback_cache
  fi

  if ! kill -0 "${SERVER_PID}" 2>/dev/null; then
    wait "${SERVER_PID}" || status=$?
    echo "Stream server exited unexpectedly with status ${status:-1}"
    exit "${status:-1}"
  fi

  sleep 1
done

#!/usr/bin/env bash
set -euo pipefail

CPU_PID_FILE="/tmp/server-monitor-cpu-test.pids"
RAM_SIZE_MB="${RAM_SIZE_MB:-1024}"
DISK_TEST_FILE="${DISK_TEST_FILE:-/tmp/server-monitor-disk-test-file}"
DISK_SIZE_GB="${DISK_SIZE_GB:-5}"

usage() {
  cat <<'EOF'
Usage:
  ./simulate-load.sh cpu-start [workers]
  ./simulate-load.sh cpu-stop
  ./simulate-load.sh ram
  ./simulate-load.sh disk-create
  ./simulate-load.sh disk-delete
  ./simulate-load.sh status

Environment variables:
  RAM_SIZE_MB      RAM size to allocate. Default: 1024
  DISK_SIZE_GB     Disk test file size. Default: 5
  DISK_TEST_FILE   Disk test file path. Default: /tmp/server-monitor-disk-test-file
EOF
}

cpu_start() {
  local workers="${1:-1}"

  if ! [[ "$workers" =~ ^[0-9]+$ ]] || [ "$workers" -lt 1 ]; then
    echo "workers must be a positive number"
    exit 1
  fi

  : > "$CPU_PID_FILE"

  for _ in $(seq 1 "$workers"); do
    yes > /dev/null &
    echo "$!" >> "$CPU_PID_FILE"
  done

  echo "Started $workers CPU worker(s). PID file: $CPU_PID_FILE"
  echo "Stop with: ./simulate-load.sh cpu-stop"
}

cpu_stop() {
  if [ ! -f "$CPU_PID_FILE" ]; then
    echo "No CPU test PID file found."
    return
  fi

  while read -r pid; do
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      kill "$pid"
      echo "Stopped CPU test process: $pid"
    fi
  done < "$CPU_PID_FILE"

  rm -f "$CPU_PID_FILE"
}

ram_test() {
  python3 -c '
import sys

size_mb = int(sys.argv[1])
print(f"Allocating {size_mb} MB RAM.")
print("Press Enter or Ctrl+C to release memory.")

data = bytearray(size_mb * 1024 * 1024)
input()
' "$RAM_SIZE_MB"
}

disk_create() {
  if [ -f "$DISK_TEST_FILE" ]; then
    echo "Disk test file already exists: $DISK_TEST_FILE"
    exit 1
  fi

  fallocate -l "${DISK_SIZE_GB}G" "$DISK_TEST_FILE"
  echo "Created disk test file: $DISK_TEST_FILE (${DISK_SIZE_GB}G)"
  df -h /
}

disk_delete() {
  rm -f "$DISK_TEST_FILE"
  echo "Deleted disk test file: $DISK_TEST_FILE"
  df -h /
}

status() {
  echo "=== CPU Test Processes ==="
  if [ -f "$CPU_PID_FILE" ]; then
    while read -r pid; do
      ps -p "$pid" -o pid,comm,%cpu,%mem || true
    done < "$CPU_PID_FILE"
  else
    echo "No CPU test PID file found."
  fi

  echo
  echo "=== Memory ==="
  free -h

  echo
  echo "=== Disk ==="
  df -h /

  echo
  echo "=== Disk Test File ==="
  if [ -f "$DISK_TEST_FILE" ]; then
    ls -lh "$DISK_TEST_FILE"
  else
    echo "No disk test file found."
  fi
}

case "${1:-}" in
  cpu-start)
    cpu_start "${2:-1}"
    ;;
  cpu-stop)
    cpu_stop
    ;;
  ram)
    ram_test
    ;;
  disk-create)
    disk_create
    ;;
  disk-delete)
    disk_delete
    ;;
  status)
    status
    ;;
  *)
    usage
    exit 1
    ;;
esac

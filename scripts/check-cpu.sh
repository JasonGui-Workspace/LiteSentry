#!/usr/bin/env bash
set -u

echo "=== CPU Diagnosis ==="
echo "Time: $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo

echo "=== Load Average ==="
uptime
echo

echo "=== CPU Summary ==="
top -bn1 | head -n 5
echo

echo "=== Top CPU Processes ==="
ps -eo pid,ppid,user,comm,%cpu,%mem --sort=-%cpu | head -n 11
echo

echo "=== Docker Container CPU Usage ==="
if command -v docker >/dev/null 2>&1; then
  docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}\t{{.BlockIO}}"
else
  echo "docker command not found"
fi
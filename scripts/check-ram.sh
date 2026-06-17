#!/usr/bin/env bash
set -u

echo "=== RAM Diagnosis ==="
echo "Time: $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo

echo "=== Memory Summary ==="
free -h
echo

echo "=== VMStat Memory Snapshot ==="
vmstat -s | head -n 20
echo

echo "=== Top Memory Processes ==="
ps -eo pid,ppid,user,comm,%cpu,%mem,rss,vsz --sort=-%mem | head -n 11
echo

echo "=== Docker Container Memory Usage ==="
if command -v docker >/dev/null 2>&1; then
  docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}"
else
  echo "docker command not found"
fi
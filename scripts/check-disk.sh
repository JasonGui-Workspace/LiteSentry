#!/usr/bin/env bash
set -u

echo "=== Disk Diagnosis ==="
echo "Time: $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo

echo "=== Filesystem Usage ==="
df -hT /
echo

echo "=== Inode Usage ==="
df -ih /
echo

echo "=== Largest Directories Under Root ==="
du -xhd1 / 2>/dev/null | sort -hr | head -n 15
echo

echo "=== Largest Directories Under /var ==="
du -xhd1 /var 2>/dev/null | sort -hr | head -n 15
echo

echo "=== Docker Disk Usage ==="
if command -v docker >/dev/null 2>&1; then
  docker system df
else
  echo "docker command not found"
fi
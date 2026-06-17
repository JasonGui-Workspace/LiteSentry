```
Server Alert
Time: 12:37:00

CPU: 5.4% OK
RAM: 23.5% OK
Disk: 72% HIGH

RAM Usage: 1.9/7.9GB
Disk Usage: 69.6/96.7GB
Available Disk: 27.1GB

Diagnosis:
Severity: Medium

Cause: Disk usage at 72% (27.1GB available) but only ~9.6GB accounted
for in top-level directories, suggesting a large amount of disk space
consumed by open deleted files or unmapped data.

Evidence:
- Filesystem shows 70GB used, yet the sum of largest directories
  under / is only ~9.4GB.
- Docker usage is only ~3.1GB, not explaining the missing ~60GB.

Action:
- Run lsof +L1 to identify processes holding deleted files and
  restart or release them.
- Investigate /var/lib/docker and other hidden directories with
  du --exclude or as root to confirm total usage.
```

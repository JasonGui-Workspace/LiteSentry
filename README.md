<p align="right">English | <a href="README.zh.md">中文</a></p>

<h1 align="center">LiteSentry</h1>

<p align="center">
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/platform-Linux-blue.svg" alt="Platform">
</p>

<p align="center">
  <a href="https://www.netdata.cloud/"><img src="https://img.shields.io/badge/Netdata-00AB44?style=flat&logo=netdata&logoColor=white" alt="Netdata"></a>
  <a href="https://n8n.io/"><img src="https://img.shields.io/badge/n8n-EA4B71?style=flat&logo=n8n&logoColor=white" alt="n8n"></a>
  <a href="https://www.python.org/"><img src="https://img.shields.io/badge/Python-3776AB?style=flat&logo=python&logoColor=white" alt="Python"></a>
  <img src="https://img.shields.io/badge/Bash-4EAA25?style=flat&logo=gnubash&logoColor=white" alt="Bash">
  <a href="https://www.deepseek.com/"><img src="https://img.shields.io/badge/DeepSeek-4D6BFE?style=flat&logoColor=white" alt="DeepSeek"></a>
  <a href="https://telegram.org/"><img src="https://img.shields.io/badge/Telegram-26A5E4?style=flat&logo=telegram&logoColor=white" alt="Telegram"></a>
  <a href="https://www.docker.com/"><img src="https://img.shields.io/badge/Docker-2496ED?style=flat&logo=docker&logoColor=white" alt="Docker"></a>
</p>

A lightweight server monitoring and alerting solution. It collects metrics via **Netdata**, orchestrates workflows with **n8n**, automatically analyzes anomalies using **AI (DeepSeek)**, and pushes structured diagnostic reports to **Telegram**.

> **Note:** This is a minimal, quick-to-deploy implementation suited for personal servers or small teams. Please review the [Security Notes](#security-notes) before using it in a production environment.

---

## Table of Contents

- [Table of Contents](#table-of-contents)
- [Tech Stack](#tech-stack)
- [Features](#features)
- [Architecture Overview](#architecture-overview)
- [Comparison with Professional Monitoring Solutions](#comparison-with-professional-monitoring-solutions)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
  - [1. Deploy Netdata (Metrics Collection)](#1-deploy-netdata-metrics-collection)
  - [2. Deploy n8n (Workflow Engine)](#2-deploy-n8n-workflow-engine)
  - [3. Deploy Diagnosis Agent](#3-deploy-diagnosis-agent)
  - [4. Deploy Diagnosis Shell Scripts](#4-deploy-diagnosis-shell-scripts)
  - [5. Import the n8n Workflow](#5-import-the-n8n-workflow)
  - [6. Firewall Configuration](#6-firewall-configuration)
- [Workflow Configuration](#workflow-configuration)
- [Alert Thresholds](#alert-thresholds)
- [Testing](#testing)
- [Sample Output](#sample-output)
- [Security Notes](#security-notes)
- [Project Structure](#project-structure)
- [License](#license)

---

## Tech Stack

| Component | Technology | Purpose |
|-----------|------------|---------|
| Metrics collection | [Netdata](https://www.netdata.cloud/) | Real-time CPU, RAM, and disk data collection via REST API |
| Workflow engine | [n8n](https://n8n.io/) | Scheduled polling, data processing, and alert logic orchestration |
| Diagnosis service | Python 3 (stdlib) | Lightweight HTTP server that executes diagnosis scripts on demand |
| Diagnosis scripts | Bash | Collects top processes, memory snapshots, disk distribution, and more |
| AI analysis | [DeepSeek](https://www.deepseek.com/) (OpenAI-compatible API) | Analyzes diagnostic data and generates structured root-cause analysis |
| Alert notifications | [Telegram Bot API](https://core.telegram.org/bots/api) | Pushes alert messages to a specified channel or group |
| Containerization | Docker + Docker Compose | Runs Netdata and n8n |
| Process management | systemd | Manages the Diagnosis Agent lifecycle |
| Firewall | UFW | Restricts sensitive ports to Docker internal network only |

---

## Features

- **Real-time metrics collection**: Monitors CPU, RAM, and disk usage via Netdata
- **Scheduled health checks**: n8n automatically polls metrics every 30 minutes and evaluates alert conditions
- **AI-powered diagnosis**: When thresholds are exceeded, diagnosis scripts are executed and raw output is sent to DeepSeek LLM, generating a structured report (severity / cause / evidence / recommended actions)
- **Telegram alerts**: Alert messages with AI analysis are pushed to Telegram in real time
- **Lightweight and non-invasive**: All components run via Docker or systemd — no additional database required
- **Token authentication**: The diagnosis service authenticates requests via the `X-Diag-Token` header
- **Firewall protection**: UFW restricts sensitive ports to Docker subnet access only

---

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────────────────┐
│                             Linux Server                                 │
│                                                                          │
│  ┌─────────────┐    REST API    ┌──────────────────────────┐             │
│  │   Netdata   │◄────────────── │       n8n Workflow       ├─────────────┼──► ┌─────────────┐
│  │ (port 19999)│                │   (Schedule: 30 min)     │◄────────────┼─── │   DeepSeek  │
│  └─────────────┘                │                          │             │    │  (LLM API)  │
│                                 │  1. Fetch CPU/RAM/Disk   │             │    └─────────────┘
│  ┌─────────────┐   HTTP + Token │  2. Check Thresholds     │             │
│  │  Diagnosis  │◄────────────── │  3. Request Diagnosis    │             │
│  │   Agent     │                │  4. Build AI Prompt      │             │
│  │ (port 18080)│                │  5. Call DeepSeek LLM    │             │    ┌─────────────┐
│  └──────┬──────┘                │  6. Send Telegram Alert  ├─────────────┼──► │   Telegram  │
│         │                       └──────────────────────────┘             │    │    Alert    │
│         │ subprocess                                                     │    └─────────────┘
│  ┌──────▼───────┐                                                        │
│  │ Shell Scripts│                                                        │
│  │ check-cpu.sh │                                                        │
│  │ check-ram.sh │                                                        │
│  │ check-disk.sh│                                                        │
│  └──────────────┘                                                        │
└──────────────────────────────────────────────────────────────────────────┘
```

**n8n Workflow — actual node graph:**

![n8n Workflow](public/workflow.png)

**Data flow:**

1. Scheduled trigger fires → fetches CPU, RAM, and Disk data from Netdata in parallel
2. Calculates usage percentages and compares against thresholds
3. If an alert is triggered → calls the corresponding Diagnosis Agent endpoint (`/diagnose/cpu`, etc.)
4. Diagnosis Agent runs shell scripts and returns detailed system information
5. n8n assembles a prompt and calls the DeepSeek AI Agent
6. AI returns a structured analysis, which n8n sends to Telegram

---

## Comparison with Professional Monitoring Solutions

| Dimension | This Solution | Prometheus + Grafana + AlertManager |
|-----------|--------------|--------------------------------------|
| Deployment complexity | Low, works out of the box | High — requires configuring exporters, rules, and dashboards |
| Resource usage | Very low (<50 MB RAM) | Higher — multiple services running |
| Observability depth | Basic metrics + AI analysis | Full metrics + visualization + historical queries |
| Alert flexibility | Configured via n8n nodes | PromQL rules — extremely flexible |
| AI analysis | Built-in LLM diagnosis | Requires custom integration |
| Best suited for | Personal VPS, small teams | Medium to large production environments |
| Learning curve | Low | Steeper |

**Positioning:** This is an entry-level, quick-to-deploy solution for users who are not familiar with a professional monitoring stack. If you need finer-grained metrics, historical data analysis, or multi-server management, consider migrating to the Prometheus ecosystem.

---

## Prerequisites

- Linux server (Debian / Ubuntu recommended)
- [Docker](https://docs.docker.com/engine/install/debian/) installed
- Python 3.8+
- Telegram Bot (Bot Token and Chat ID required)
- DeepSeek API Key (or any other OpenAI-compatible LLM)

---

## Quick Start

### 1. Deploy Netdata (Metrics Collection)

```bash
mkdir -p /opt/docker/netdata
# Upload docker/netdata/docker-compose.yml to this directory
cd /opt/docker/netdata
docker compose up -d
```

**Get the Docker subnet address (needed for firewall configuration later):**

```bash
docker network inspect bridge
# Look for a field similar to "Subnet": "172.18.0.0/16"
```

> The Netdata dashboard listens on port `19999` by default. It is recommended to access it via an SSH tunnel rather than exposing it to the public internet.

---

### 2. Deploy n8n (Workflow Engine)

```bash
mkdir -p /opt/docker/n8n
# Upload docker/n8n/docker-compose.yml to this directory
cd /opt/docker/n8n
docker compose up -d
```

n8n console: `http://<your-server-ip>:5678`

> For production use, configure HTTPS with a reverse proxy (e.g., Nginx) and enable `N8N_SECURE_COOKIE`.

---

### 3. Deploy Diagnosis Agent

```bash
# Create the working directory
sudo mkdir -p /opt/server-monitor

# Upload agent/diagnosis-agent.py
sudo nano /opt/server-monitor/diagnosis-agent.py

# Upload and configure the environment file
sudo nano /opt/server-monitor/diag-agent.env
```

Example `diag-agent.env` content (see `agent/diag-agent.env.example`):

```env
DIAG_HOST=0.0.0.0
DIAG_PORT=18080
DIAG_TOKEN=your_strong_secret_token_here
DIAG_MAX_OUTPUT_CHARS=12000
DIAG_TIMEOUT_SECONDS=20
```

**Protect the environment file:**

```bash
sudo chmod 600 /opt/server-monitor/diag-agent.env
sudo chown root:root /opt/server-monitor/diag-agent.env
```

**Register as a systemd service:**

```bash
# Upload agent/server-monitor-diag-agent.service
sudo nano /etc/systemd/system/server-monitor-diag-agent.service

sudo systemctl daemon-reload
sudo systemctl enable --now server-monitor-diag-agent
sudo systemctl status server-monitor-diag-agent
```

**Verify the service is running:**

```bash
# Test from the server itself (open a new SSH connection)
curl -H "X-Diag-Token: your_token" http://127.0.0.1:18080/diagnose/cpu
```

---

### 4. Deploy Diagnosis Shell Scripts

```bash
sudo mkdir -p /opt/server-monitor/scripts

# Upload the three scripts from the scripts/ directory
sudo nano /opt/server-monitor/scripts/check-cpu.sh
sudo nano /opt/server-monitor/scripts/check-ram.sh
sudo nano /opt/server-monitor/scripts/check-disk.sh

# Grant execute permissions
sudo chmod +x /opt/server-monitor/scripts/check-cpu.sh
sudo chmod +x /opt/server-monitor/scripts/check-ram.sh
sudo chmod +x /opt/server-monitor/scripts/check-disk.sh
```

---

### 5. Import the n8n Workflow

1. Log in to the n8n console
2. Go to **Workflows** → **Import from File**
3. Import `workflow/monitoring-workflow.json`
4. Configure the following:

**Header Auth (Request Diagnosis Reports node):**
- Name: `X-Diag-Token`
- Value: must match `DIAG_TOKEN` in `diag-agent.env`

**Telegram configuration:**
- Get Bot Token: refer to the [n8n Telegram docs](https://docs.n8n.io/integrations/builtin/credentials/telegram/)
- Get Chat ID: refer to [this guide](https://gist.github.com/nafiesl/4ad622f344cd1dc3bb1ecbe468ff9f8a)
- Enter the above credentials in the **Send alert message** and **Send log message** nodes

**DeepSeek configuration:**
- Enter your API Key in the **DeepSeek Chat Model** node
- You can also replace it with any other OpenAI-compatible LLM (e.g., OpenAI, local Ollama, etc.)

5. Activate the workflow

---

### 6. Firewall Configuration

**Restrict Netdata port (19999) to Docker subnet only:**

```bash
sudo ufw allow from 172.18.0.0/16 to any port 19999 proto tcp
sudo ufw deny 19999
```

**Restrict Diagnosis Agent port (18080) to Docker subnet only:**

```bash
sudo ufw allow from 172.18.0.0/16 to any port 18080 proto tcp
sudo ufw deny 18080
```

**Ensure SSH is allowed, then enable the firewall:**

```bash
sudo ufw allow OpenSSH
sudo ufw enable
sudo ufw status verbose
```

---

## Workflow Configuration

| Node | Description |
|------|-------------|
| Schedule Trigger | Fires every 30 minutes |
| Fetch CPU / RAM / Disk Usage | Fetches Netdata API data in parallel |
| Convert CPU / RAM / Disk Usage | Parses raw data and calculates usage percentages |
| Check Status | Compares against thresholds and sets alert flags |
| Check alertNeed | Branch: alert path for threshold breaches, log path otherwise |
| Generate Request URLs | Builds the list of diagnosis endpoints to call |
| Request Diagnosis Reports | Calls the Diagnosis Agent |
| Merge Diagnosis with Alert Summary | Merges alert summary with diagnosis output |
| Build Prompt | Constructs the prompt sent to the LLM |
| AI Agent + DeepSeek Chat Model | AI analyzes the diagnostic data |
| Send alert message | Sends alert + AI analysis to Telegram |
| Send log message | (Optional) Sends a health check log on every poll cycle — disabled by default |

---

## Alert Thresholds

Default thresholds are defined in the **Check Status** node:

| Metric | Threshold |
|--------|-----------|
| CPU usage | > 80% |
| RAM usage | > 85% |
| Disk usage | > 85% |

To change them, edit the JavaScript code in the **Check Status** node in n8n.

---

## Testing

Use `test/simulate-load.sh` to simulate server load.

> It is recommended to temporarily lower the thresholds (e.g., CPU > 3, RAM > 20, Disk > 10) before testing to confirm alerts are triggered, then restore them to the production values.

```bash
chmod +x test/simulate-load.sh
```

**CPU stress test:**

```bash
# Start 1 worker
./test/simulate-load.sh cpu-start 1

# Start 2 workers
./test/simulate-load.sh cpu-start 2

# Stop CPU stress test
./test/simulate-load.sh cpu-stop
```

**RAM stress test:**

```bash
# Allocate 1024 MB by default — press Enter or Ctrl+C to release
./test/simulate-load.sh ram

# Allocate a custom amount (e.g., 2048 MB)
RAM_SIZE_MB=2048 ./test/simulate-load.sh ram
```

> If your SSH session times out before you can release memory manually, kill the process from a new SSH session:
> ```bash
> ps -eo pid,ppid,comm,args,%mem --sort=-%mem | head -n 20
> sudo kill -9 <PID>
> ```

**Disk stress test:**

```bash
# Create a 5 GB test file by default
./test/simulate-load.sh disk-create

# Create a custom-size file (e.g., 10 GB)
DISK_SIZE_GB=10 ./test/simulate-load.sh disk-create

# Delete the test file (required after testing)
./test/simulate-load.sh disk-delete
```

**Check current status:**

```bash
./test/simulate-load.sh status
```

**Post-test cleanup verification:**

```bash
./test/simulate-load.sh cpu-stop
./test/simulate-load.sh disk-delete
./test/simulate-load.sh status
```

---

## Sample Output

**Alert message (with AI diagnosis):**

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

**Health check log (no alert):**

```
Server Health Check
Time: 12:55:00

CPU: 4.4% OK
RAM: 24% OK
Disk: 9.9% OK

RAM Usage: 1.9/7.9GB
Disk Usage: 9.6/96.7GB
Available Disk: 87.1GB
```

---

## Security Notes

**This solution is designed for quick setup. Please consider the following before deploying to production:**

- **HTTPS**: n8n does not enable HTTPS by default. Configure a reverse proxy (e.g., Nginx) with an SSL certificate
- **Secure Cookie**: `N8N_SECURE_COOKIE: "false"` in the n8n config is for HTTP-only testing — set it to `true` in production
- **Diagnosis Agent Token**: Use a sufficiently long random string as `DIAG_TOKEN` — avoid simple passwords
- **Port exposure**: Netdata (19999) and the Diagnosis Agent (18080) must not be exposed to the public internet — restrict them to the Docker subnet
- **Env file permissions**: `diag-agent.env` must be set to `chmod 600` to prevent other users from reading the token
- **Running as root**: The Diagnosis Agent runs as root to execute diagnosis commands — consider dropping privileges if your environment allows it

---

## Project Structure

```
.
├── agent/
│   ├── diagnosis-agent.py                 # Diagnosis Agent main program
│   ├── diag-agent.env.example             # Environment variable example
│   └── server-monitor-diag-agent.service  # systemd service file
├── docker/
│   ├── n8n/
│   │   └── docker-compose.yml             # n8n container config
│   └── netdata/
│       └── docker-compose.yml             # Netdata container config
├── scripts/
│   ├── check-cpu.sh                       # CPU diagnosis script
│   ├── check-ram.sh                       # RAM diagnosis script
│   └── check-disk.sh                      # Disk diagnosis script
├── workflow/
│   └── monitoring-workflow.json           # n8n workflow import file
├── test/
│   └── simulate-load.sh                   # Load simulation script
└── examples/
    ├── sample-alert.md                    # Sample alert output
    └── sample-log.md                      # Sample health log output
```

---

## License

This project is licensed under the [MIT License](LICENSE).

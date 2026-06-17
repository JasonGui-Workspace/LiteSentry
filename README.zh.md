<p align="right"><a href="README.md">English</a> | 中文</p>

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

一套面向入门级服务器的轻量监控告警方案。通过 **Netdata** 采集指标、**n8n** 编排工作流、**AI（DeepSeek）** 自动分析异常原因，并将结构化诊断报告推送至 **Telegram**。

> **注意：** 这是一套快速上手的最简实现，适合个人服务器或小团队使用。请参考[安全说明](#安全说明)评估是否适合你的生产环境。

---

## 目录

- [目录](#目录)
- [技术栈](#技术栈)
- [功能特性](#功能特性)
- [架构概览](#架构概览)
- [与专业监控方案对比](#与专业监控方案对比)
- [前置要求](#前置要求)
- [快速开始](#快速开始)
  - [1. 部署 Netdata（指标采集）](#1-部署-netdata指标采集)
  - [2. 部署 n8n（工作流引擎）](#2-部署-n8n工作流引擎)
  - [3. 部署 Diagnosis Agent（诊断服务）](#3-部署-diagnosis-agent诊断服务)
  - [4. 部署诊断 Shell 脚本](#4-部署诊断-shell-脚本)
  - [5. 导入 n8n Workflow](#5-导入-n8n-workflow)
  - [6. 防火墙配置](#6-防火墙配置)
- [Workflow 配置说明](#workflow-配置说明)
- [告警阈值](#告警阈值)
- [测试](#测试)
- [示例输出](#示例输出)
- [安全说明](#安全说明)
- [目录结构](#目录结构)
- [License](#license)

---

## 技术栈

| 组件 | 技术 | 用途 |
|------|------|------|
| 指标采集 | [Netdata](https://www.netdata.cloud/) | 实时采集 CPU、RAM、磁盘数据，提供 REST API |
| 工作流引擎 | [n8n](https://n8n.io/) | 定时调度、数据处理、告警逻辑编排 |
| 诊断服务 | Python 3 (stdlib) | 轻量 HTTP 服务，按需执行诊断脚本 |
| 诊断脚本 | Bash | 采集 top 进程、内存快照、磁盘分布等原始数据 |
| AI 分析 | [DeepSeek](https://www.deepseek.com/)（兼容 OpenAI API） | 分析诊断数据，输出结构化根因分析 |
| 告警通知 | [Telegram Bot API](https://core.telegram.org/bots/api) | 推送告警消息至指定频道或群组 |
| 容器化 | Docker + Docker Compose | 运行 Netdata 与 n8n |
| 进程守护 | systemd | 管理 Diagnosis Agent 的生命周期 |
| 防火墙 | UFW | 限制敏感端口仅在 Docker 内网可访问 |

---

## 功能特性

- **实时指标采集**：通过 Netdata 监控 CPU、RAM、磁盘使用率
- **定时巡检**：n8n 每 30 分钟自动拉取指标并判断是否触发告警
- **AI 诊断分析**：超出阈值时，自动执行诊断脚本并将原始数据送入 DeepSeek LLM，生成结构化诊断报告（严重程度 / 原因 / 证据 / 建议操作）
- **Telegram 推送**：告警 + AI 分析结果实时推送至 Telegram
- **轻量无侵入**：全部组件通过 Docker 或 systemd 运行，不依赖额外数据库
- **Token 鉴权**：诊断服务通过 `X-Diag-Token` 请求头进行鉴权
- **防火墙保护**：通过 UFW 将敏感端口限制在 Docker 内网访问

---

## 架构概览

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

**n8n Workflow 实际节点图：**

![n8n Workflow](public/workflow.png)

**数据流：**

1. n8n 定时触发 → 并行拉取 Netdata CPU / RAM / Disk 数据
2. 计算使用率，与阈值比较
3. 若触发告警 → 调用 Diagnosis Agent 的对应端点（`/diagnose/cpu` 等）
4. Diagnosis Agent 执行 Shell 脚本，返回详细系统信息
5. n8n 拼装 Prompt，调用 DeepSeek AI Agent
6. AI 返回结构化分析，发送至 Telegram

---

## 与专业监控方案对比

| 对比维度 | 本方案 | Prometheus + Grafana + AlertManager |
|---------|--------|-------------------------------------|
| 部署复杂度 | 低，开箱即用 | 高，需要配置 exporter、rules、dashboards |
| 资源占用 | 极低（<50MB RAM） | 较高（多个服务） |
| 可观测性深度 | 基础指标 + AI 分析 | 全量指标 + 可视化 + 历史查询 |
| 告警灵活性 | 通过 n8n 节点配置 | PromQL 规则，极度灵活 |
| AI 分析能力 | 内置 LLM 诊断 | 需自行集成 |
| 适合场景 | 个人 VPS、小团队 | 中大型生产环境 |
| 学习曲线 | 低 | 较高 |

**本方案的定位：** 入门级、快速上手、适合对专业监控栈不熟悉的用户。如需更细粒度的指标、历史数据分析或多服务器管理，建议迁移至 Prometheus 生态。

---

## 前置要求

- Linux 服务器（推荐 Debian / Ubuntu）
- [Docker](https://docs.docker.com/engine/install/debian/) 已安装
- Python 3.8+
- Telegram Bot（需要 Bot Token 和 Chat ID）
- DeepSeek API Key（或其他兼容 OpenAI 格式的 LLM）

---

## 快速开始

### 1. 部署 Netdata（指标采集）

```bash
mkdir -p /opt/docker/netdata
# 将 docker/netdata/docker-compose.yml 上传至该目录
cd /opt/docker/netdata
docker compose up -d
```

**获取 Docker 子网地址（后续防火墙配置需要）：**

```bash
docker network inspect bridge
# 找到类似 "Subnet": "172.18.0.0/16" 的字段
```

> Netdata Dashboard 默认监听 `19999` 端口。建议通过 SSH 隧道访问，不要直接对公网开放。

---

### 2. 部署 n8n（工作流引擎）

```bash
mkdir -p /opt/docker/n8n
# 将 docker/n8n/docker-compose.yml 上传至该目录
cd /opt/docker/n8n
docker compose up -d
```

n8n 控制台地址：`http://<your-server-ip>:5678`

> 生产环境请配置 HTTPS 和反向代理（如 Nginx），并开启 `N8N_SECURE_COOKIE`。

---

### 3. 部署 Diagnosis Agent（诊断服务）

```bash
# 创建工作目录
sudo mkdir -p /opt/server-monitor

# 上传 agent/diagnosis-agent.py
sudo nano /opt/server-monitor/diagnosis-agent.py

# 上传并配置环境变量文件
sudo nano /opt/server-monitor/diag-agent.env
```

`diag-agent.env` 内容示例（参考 `agent/diag-agent.env.example`）：

```env
DIAG_HOST=0.0.0.0
DIAG_PORT=18080
DIAG_TOKEN=your_strong_secret_token_here
DIAG_MAX_OUTPUT_CHARS=12000
DIAG_TIMEOUT_SECONDS=20
```

**保护环境变量文件：**

```bash
sudo chmod 600 /opt/server-monitor/diag-agent.env
sudo chown root:root /opt/server-monitor/diag-agent.env
```

**注册为 systemd 服务：**

```bash
# 上传 agent/server-monitor-diag-agent.service
sudo nano /etc/systemd/system/server-monitor-diag-agent.service

sudo systemctl daemon-reload
sudo systemctl enable --now server-monitor-diag-agent
sudo systemctl status server-monitor-diag-agent
```

**验证服务正常运行：**

```bash
# 在服务器本机测试（新开一个 SSH 连接）
curl -H "X-Diag-Token: your_token" http://127.0.0.1:18080/diagnose/cpu
```

---

### 4. 部署诊断 Shell 脚本

```bash
sudo mkdir -p /opt/server-monitor/scripts

# 上传 scripts/ 目录下的三个脚本
sudo nano /opt/server-monitor/scripts/check-cpu.sh
sudo nano /opt/server-monitor/scripts/check-ram.sh
sudo nano /opt/server-monitor/scripts/check-disk.sh

# 赋予执行权限
sudo chmod +x /opt/server-monitor/scripts/check-cpu.sh
sudo chmod +x /opt/server-monitor/scripts/check-ram.sh
sudo chmod +x /opt/server-monitor/scripts/check-disk.sh
```

---

### 5. 导入 n8n Workflow

1. 登录 n8n 控制台
2. 进入 **Workflows** → **Import from File**
3. 导入 `workflow/monitoring-workflow.json`
4. 配置以下内容：

**Header Auth（Request Diagnosis Reports 节点）：**
- Name：`X-Diag-Token`
- Value：与 `diag-agent.env` 中 `DIAG_TOKEN` 一致

**Telegram 配置：**
- 获取 Bot Token：参考 [n8n Telegram 文档](https://docs.n8n.io/integrations/builtin/credentials/telegram/)
- 获取 Chat ID：参考 [这篇教程](https://gist.github.com/nafiesl/4ad622f344cd1dc3bb1ecbe468ff9f8a)
- 在 **Send alert message** 和 **Send log message** 节点中填入以上信息

**DeepSeek 配置：**
- 在 **DeepSeek Chat Model** 节点中填入 API Key
- 也可替换为其他兼容 OpenAI 格式的 LLM（如 OpenAI、本地 Ollama 等）

5. 激活 Workflow

---

### 6. 防火墙配置

**限制 Netdata 端口（19999）仅允许 Docker 子网访问：**

```bash
sudo ufw allow from 172.18.0.0/16 to any port 19999 proto tcp
sudo ufw deny 19999
```

**限制 Diagnosis Agent 端口（18080）仅允许 Docker 子网访问：**

```bash
sudo ufw allow from 172.18.0.0/16 to any port 18080 proto tcp
sudo ufw deny 18080
```

**确保 SSH 端口已放行，然后启用防火墙：**

```bash
sudo ufw allow OpenSSH
sudo ufw enable
sudo ufw status verbose
```

---

## Workflow 配置说明

| 节点 | 说明 |
|------|------|
| Schedule Trigger | 每 30 分钟执行一次 |
| Fetch CPU / RAM / Disk Usage | 并行拉取 Netdata API 数据 |
| Convert CPU / RAM / Disk Usage | 解析原始数据，计算使用率百分比 |
| Check Status | 与阈值对比，生成告警标志 |
| Check alertNeed | 分叉：有告警走诊断流程，无告警走日志流程 |
| Generate Request URLs | 生成需要诊断的端点列表 |
| Request Diagnosis Reports | 调用 Diagnosis Agent |
| Merge Diagnosis with Alert Summary | 合并告警摘要与诊断数据 |
| Build Prompt | 构建发给 LLM 的 Prompt |
| AI Agent + DeepSeek Chat Model | AI 分析诊断数据 |
| Send alert message | 发送告警 + AI 分析到 Telegram |
| Send log message | （可选）每次巡检发送健康日志，默认关闭 |

---

## 告警阈值

默认阈值在 **Check Status** 节点中定义：

| 指标 | 阈值 |
|------|------|
| CPU 使用率 | > 80% |
| RAM 使用率 | > 85% |
| 磁盘使用率 | > 85% |

如需修改，在 n8n 中编辑 **Check Status** 节点的 JavaScript 代码即可。

---

## 测试

使用 `test/simulate-load.sh` 脚本模拟服务器压力。

> 建议在测试前临时降低阈值（如 CPU > 3, RAM > 20, Disk > 10），确认告警触发后再改回正式值。

```bash
chmod +x test/simulate-load.sh
```

**CPU 压测：**

```bash
# 启动 1 个 worker
./test/simulate-load.sh cpu-start 1

# 启动 2 个 worker
./test/simulate-load.sh cpu-start 2

# 停止 CPU 压测
./test/simulate-load.sh cpu-stop
```

**RAM 压测：**

```bash
# 默认占用 1024 MB，按 Enter 或 Ctrl+C 释放
./test/simulate-load.sh ram

# 自定义占用 2048 MB
RAM_SIZE_MB=2048 ./test/simulate-load.sh ram
```

> 若 SSH 连接超时导致无法手动释放，可在新的 SSH 会话中手动 kill：
> ```bash
> ps -eo pid,ppid,comm,args,%mem --sort=-%mem | head -n 20
> sudo kill -9 <PID>
> ```

**Disk 压测：**

```bash
# 默认创建 5GB 测试文件
./test/simulate-load.sh disk-create

# 自定义创建 10GB
DISK_SIZE_GB=10 ./test/simulate-load.sh disk-create

# 删除测试文件（测试结束后必须执行）
./test/simulate-load.sh disk-delete
```

**查看当前状态：**

```bash
./test/simulate-load.sh status
```

**测试结束后清理确认：**

```bash
./test/simulate-load.sh cpu-stop
./test/simulate-load.sh disk-delete
./test/simulate-load.sh status
```

---

## 示例输出

**告警消息（附 AI 诊断）：**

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

**健康检查日志（无告警）：**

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

## 安全说明

**本方案为快速上手设计，以下几点在生产环境中请务必考虑：**

- **HTTPS**：n8n 默认不启用 HTTPS，建议配置 Nginx 反向代理并申请 SSL 证书
- **Secure Cookie**：n8n 配置中 `N8N_SECURE_COOKIE: "false"` 仅供 HTTP 环境测试，正式环境请改为 `true`
- **Diagnosis Agent Token**：请使用足够长的随机字符串作为 `DIAG_TOKEN`，避免使用简单密码
- **端口暴露**：Netdata（19999）和 Diagnosis Agent（18080）不应对公网开放，严格限制在 Docker 子网
- **env 文件权限**：`diag-agent.env` 必须设置 `chmod 600`，避免其他用户读取 Token
- **Root 运行**：Diagnosis Agent 当前以 root 身份运行以执行诊断命令，可根据实际需要降权

---

## 目录结构

```
.
├── agent/
│   ├── diagnosis-agent.py          # 诊断服务主程序
│   ├── diag-agent.env.example      # 环境变量配置示例
│   └── server-monitor-diag-agent.service  # systemd 服务文件
├── docker/
│   ├── n8n/
│   │   └── docker-compose.yml      # n8n 容器配置
│   └── netdata/
│       └── docker-compose.yml      # Netdata 容器配置
├── scripts/
│   ├── check-cpu.sh                # CPU 诊断脚本
│   ├── check-ram.sh                # RAM 诊断脚本
│   └── check-disk.sh               # 磁盘诊断脚本
├── workflow/
│   └── monitoring-workflow.json    # n8n workflow 导入文件
├── test/
│   └── simulate-load.sh            # 压力测试脚本
└── examples/
    ├── sample-alert.md             # 告警输出示例
    └── sample-log.md               # 健康日志示例
```

---

## License

本项目基于 [MIT License](LICENSE) 开源。

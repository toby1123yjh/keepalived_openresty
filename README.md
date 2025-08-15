# OpenResty + Keepalived 高可用（简化生产版）

一个最小可用、可生产的主备高可用代理方案：
- OpenResty 提供 HTTP 管理接口与 TCP 代理端口。
- Keepalived 使用 VRRP 维护单个 VIP，故障自动切换。
- 方案保持极简：默认抢占、健康检查以 `/health` 为主判据、容器 host 网络。

## 架构概览
- 两节点部署（主/备），均运行 OpenResty 与 Keepalived（容器）。
- Keepalived 维护 VIP（默认 `10.0.0.10/24`，网卡 `eth0`）。
- 客户端通过 VIP 访问：
  - 管理接口：`http://VIP/health`、`http://VIP/proxy_status`
  - 代理端口：TCP `2888`、`8098`

## 默认参数
- VIP：`10.0.0.10/24`
- 主/备节点 IP：`10.0.0.11` / `10.0.0.12`
- 接口：`eth0`
- 端口：HTTP `80`（管理），TCP `2888`、`8098`（代理）
- 抢占：默认开启（未配置 `nopreempt`）

## 快速开始
在两台节点分别执行（先主，后备）：

1) 可选：如需修改网卡名（例如 `ens192`），在执行前设置变量：
```bash
export INTERFACE=eth0   # 默认 eth0，如有不同请改为实际网卡名
```

2) 主节点部署：
```bash
./deploy-all.sh master deploy
```

3) 备节点部署：
```bash
./deploy-all.sh backup deploy
```

4) 查看状态与健康：
```bash
# 在对应节点
./deploy-all.sh master status
./deploy-all.sh backup status
./deploy-all.sh master health
./deploy-all.sh backup health
```

5) 访问验证：
```bash
curl -s http://10.0.0.10/health
curl -s http://10.0.0.10/proxy_status
```

## 参数说明与修改点
- 根脚本变量（默认）：`deploy-all.sh` 中 `VIP/MASTER_NODE/BACKUP_NODE/INTERFACE`。
- Keepalived 网卡：通过 `export KEEPALIVED_INTERFACE="$INTERFACE"` 贯通至 `keepalived/deploy.sh`（容器 compose 内环境变量独立配置）。
- OpenResty 配置：`openresty/nginx.conf`（HTTP 管理接口与 TCP 代理端口）。
- Keepalived 配置：`keepalived/keepalived-master.conf`、`keepalived/keepalived-backup.conf`（VIP、interface、优先级）。

如修改 VIP/网卡，请同步：
- `keepalived/keepalived-*.conf` 中 `virtual_ipaddress` 与 `interface`。
- 根脚本 `deploy-all.sh` 的变量。

## 故障切换演练（建议按顺序）
A. 停 OpenResty（主节点）：
```bash
cd openresty && ./deploy.sh stop
```
预期：VIP 从主节点切至备节点。
验证：在备节点执行 `ip addr show | grep 10.0.0.10`，`ping -c 3 10.0.0.10`，`curl -s http://10.0.0.10/health`。

B. 停 Keepalived（主节点）：
```bash
cd keepalived && ./deploy.sh master stop
```
预期：备节点立刻接管 VIP。

C. 恢复：
```bash
cd keepalived && ./deploy.sh master start
```
预期：由于默认抢占，主节点恢复后收回 VIP。

## 排障建议
- 网卡名错误：`keepalived/deploy.sh` 会提示可用接口；确保配置文件与变量一致。
- 容器未运行：`docker compose ps` 与 `docker ps` 检查容器状态与日志。
- VIP 不漂移：检查 host 网络支持、容器权限（`NET_ADMIN/RAW/BROADCAST`）；Keepalived 自带 Gratuitous ARP，通常无需外部脚本。
- 管理接口无响应：在节点本机 `curl -s http://localhost/health` 验证 OpenResty 是否存活。
- 防火墙：确认 `80/2888/8098` 在节点与网络路径上放行。

## 安全建议
- 将管理接口限制在内网或仅本机访问；或通过防火墙白名单控制来源。
- 若需关闭抢占以避免抖动，可在 `keepalived-*.conf` 启用 `nopreempt`（本方案默认保持抢占）。

## 参考
- 设计与决策详见 `/.cursor/project.md`。
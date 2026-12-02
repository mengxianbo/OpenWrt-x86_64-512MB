#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "请使用 root 执行：bash install-ddns-go-lxc.sh" >&2
  exit 1
fi
ARCH="$(uname -m)"
case "$ARCH" in x86_64|amd64) ;; *) echo "仅支持 x86_64/amd64 LXC，当前：$ARCH" >&2; exit 1 ;; esac
command -v systemctl >/dev/null 2>&1 || { echo "未检测到 systemd；此安装包面向 Debian/Ubuntu systemd LXC。" >&2; exit 1; }
[[ -x ./ddns-go ]] || { echo "当前目录缺少 ddns-go 可执行文件。" >&2; exit 1; }

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="/var/backups/lucky-to-ddns-go/$STAMP"
mkdir -p "$BACKUP"

echo "===== 备份并停用 LXC 内 Lucky（不触碰 OpenWrt 固件中的 Lucky） ====="
mapfile -t UNITS < <(systemctl list-unit-files --type=service --no-legend 2>/dev/null | awk '$1 ~ /^lucky([.-].*)?\.service$/ {print $1}')
for unit in "${UNITS[@]}"; do
  systemctl disable --now "$unit" || true
  UNIT_PATH="/etc/systemd/system/$unit"
  if [[ -f "$UNIT_PATH" ]]; then
    cp -a "$UNIT_PATH" "$BACKUP/"
    rm -f "$UNIT_PATH"
  fi
done
systemctl daemon-reload

LUCKY_BIN="$(command -v lucky || true)"
if [[ -n "$LUCKY_BIN" && -f "$LUCKY_BIN" ]]; then
  cp -a "$LUCKY_BIN" "$BACKUP/lucky.binary"
  rm -f -- "$LUCKY_BIN"
fi
# 额外处理常见安装路径；仅备份/移走二进制，不删除配置和数据目录。
for candidate in /usr/bin/lucky /usr/local/bin/lucky /opt/lucky/lucky; do
  if [[ -f "$candidate" && ! -L "$candidate" ]]; then
    cp -a "$candidate" "$BACKUP/lucky-$(echo "$candidate" | tr '/' '_')"
    rm -f -- "$candidate"
  fi
done
if pgrep -x lucky >/dev/null 2>&1; then
  pkill -TERM -x lucky || true
  sleep 2
  pgrep -x lucky >/dev/null 2>&1 && pkill -KILL -x lucky || true
fi

echo "===== 安装 DDNS-GO ====="
install -d -m 0755 /usr/local/bin /var/lib/ddns-go
install -m 0755 ./ddns-go /usr/local/bin/ddns-go
cat > /etc/systemd/system/ddns-go.service <<'UNIT'
[Unit]
Description=DDNS-GO Dynamic DNS Client
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=/var/lib/ddns-go
ExecStart=/usr/local/bin/ddns-go -l :9876 -c /var/lib/ddns-go/ddns_go_config.yaml
Restart=on-failure
RestartSec=5
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now ddns-go.service
sleep 2
systemctl is-active --quiet ddns-go.service || {
  journalctl -u ddns-go.service -n 60 --no-pager || true
  echo "DDNS-GO 启动失败；Lucky 文件备份位于 $BACKUP" >&2
  exit 1
}
echo
echo "DDNS-GO 已启动并设置开机自启。"
echo "管理入口：http://<LXC_IP>:9876"
echo "配置目录：/var/lib/ddns-go/"
echo "Lucky 备份目录：$BACKUP"
echo "注意：Lucky 配置/数据未删除；请在 DDNS-GO 网页完成 DNS 服务商配置。"
